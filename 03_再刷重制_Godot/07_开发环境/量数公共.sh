#!/usr/bin/env bash
# T725 量数公共脚手架库（Bash 3.2 / Zsh 兼容；可 source 也可直接执行子命令）
# 提供：
#   1. 原子启动锁＋失效锁识别回收（被 kill -9 残留的死 PID 或超宽限期的空锁自动回收）
#   2. 整机 Godot 进程计数（严格用 pgrep -x Godot，不计 zsh/bash 外壳；上限恒 ≤ 4）
#   3. 开跑前基线指纹校验（支持 git 提交对比，变量全部花括号展开，避免 macOS Bash 3.2 UTF-8 误读）
#   4. 单场 Godot 执行（强制 --headless --audio-driver Dummy 与独立临时 HOME，检查退出码 / SCRIPT ERROR / VP_TEST_MODE / 非空 JSON）
#   5. 并行队列调度（任一子进程失败即停止派新活、等在途结束、返回非零退出码，绝不伪造 ALL_DONE）
#
# 常用环境变量（测试可覆盖）：
#   BENCH_LOCKDIR          启动锁目录（默认 /tmp/xiyou_bench_godot_spawn.lock）
#   BENCH_MAX_GODOT        整机 Godot 上限（默认 4，最大 4）
#   BENCH_POLL_SEC         等槽轮询间隔秒（默认 5）
#   BENCH_SPAWN_GRACE      拉起 Godot 后持锁宽限秒（默认 2，确保 pgrep -x Godot 看到新进程）
#   BENCH_LOCK_WAIT_SEC    等锁重试间隔秒（默认 1）
#   BENCH_LOCK_INIT_GRACE  无 pid 文件的空锁判失效宽限秒（默认 5）
#   BENCH_PROJ_REL         指纹校验时工程相对仓库根路径（默认 03_再刷重制_Godot/01_Godot工程）

_BENCH_HELD_LOCK=""

bench_godot_count() {
  local out
  out=$(pgrep -x Godot 2>/dev/null || true)
  if [ -z "${out}" ]; then
    printf '0\n'
  else
    printf '%s\n' "${out}" | wc -l | tr -d ' '
  fi
}

bench_max_godot() {
  local lim="${BENCH_MAX_GODOT:-4}"
  case "${lim}" in
    ''|*[!0-9]*) lim=4 ;;
  esac
  if [ "${lim}" -lt 1 ]; then
    lim=1
  elif [ "${lim}" -gt 4 ]; then
    lim=4
  fi
  printf '%s\n' "${lim}"
}

_bench_dir_mtime() {
  local p="$1"
  stat -f %m "${p}" 2>/dev/null || stat -c %Y "${p}" 2>/dev/null || printf '0\n'
}

_bench_pid_alive() {
  local pid="$1"
  case "${pid}" in
    ''|*[!0-9]*) return 1 ;;
  esac
  if [ "${pid}" -le 0 ]; then
    return 1
  fi
  kill -0 "${pid}" 2>/dev/null && return 0
  ps -p "${pid}" >/dev/null 2>&1 && return 0
  return 1
}

# 判断锁目录是否已失效（返回 0＝已失效可回收，1＝仍有效或刚创建）
bench_lock_is_stale() {
  local lockdir="$1"
  [ -d "${lockdir}" ] || return 1
  local pidfile="${lockdir}/pid"
  local grace="${BENCH_LOCK_INIT_GRACE:-5}"
  if [ -f "${pidfile}" ]; then
    local owner_pid
    owner_pid=$(tr -d ' \t\r\n' < "${pidfile}" 2>/dev/null || true)
    case "${owner_pid}" in
      ''|*[!0-9]*)
        local now mtime
        now=$(date +%s)
        mtime=$(_bench_dir_mtime "${lockdir}")
        [ $((now - mtime)) -ge "${grace}" ] && return 0
        return 1
        ;;
      *)
        if _bench_pid_alive "${owner_pid}"; then
          return 1
        fi
        return 0
        ;;
    esac
  fi
  # mkdir 后尚未写 pid：超过宽限期视为被强杀残留
  local now mtime
  now=$(date +%s)
  mtime=$(_bench_dir_mtime "${lockdir}")
  [ $((now - mtime)) -ge "${grace}" ] && return 0
  return 1
}

# 用二级原子锁序列化失效锁回收，避免误删别人刚抢到的新锁
bench_reclaim_stale_lock() {
  local lockdir="$1"
  local reclaim="${lockdir}.reclaim"
  if [ -d "${reclaim}" ]; then
    local rnow rmtime rpid
    rnow=$(date +%s)
    rmtime=$(_bench_dir_mtime "${reclaim}")
    rpid=$(tr -d ' \t\r\n' < "${reclaim}/pid" 2>/dev/null || true)
    if { [ -n "${rpid}" ] && ! _bench_pid_alive "${rpid}"; } || [ $((rnow - rmtime)) -ge 15 ]; then
      rm -rf "${reclaim}" 2>/dev/null || true
    fi
  fi
  mkdir "${reclaim}" 2>/dev/null || return 1
  local self_pid
  self_pid=$(exec sh -c 'echo $PPID')
  printf '%s\n' "${self_pid}" > "${reclaim}/pid" 2>/dev/null || true
  local reclaimed=1
  if [ -d "${lockdir}" ] && bench_lock_is_stale "${lockdir}"; then
    local stale_pid
    stale_pid=$(tr -d ' \t\r\n' < "${lockdir}/pid" 2>/dev/null || true)
    printf '[bench] 回收失效锁：%s（残留 pid=%s）\n' "${lockdir}" "${stale_pid:-空}" >&2
    rm -rf "${lockdir}" 2>/dev/null || true
    reclaimed=0
  fi
  rm -rf "${reclaim}" 2>/dev/null || true
  return "${reclaimed}"
}

bench_acquire_lock() {
  local lockdir="${1:-${BENCH_LOCKDIR:-/tmp/xiyou_bench_godot_spawn.lock}}"
  local wait_sec="${BENCH_LOCK_WAIT_SEC:-1}"
  local self_pid
  self_pid=$(exec sh -c 'echo $PPID')
  while true; do
    if mkdir "${lockdir}" 2>/dev/null; then
      printf '%s\n' "${self_pid}" > "${lockdir}/pid.tmp.${self_pid}" 2>/dev/null || true
      mv "${lockdir}/pid.tmp.${self_pid}" "${lockdir}/pid" 2>/dev/null || printf '%s\n' "${self_pid}" > "${lockdir}/pid"
      _BENCH_HELD_LOCK="${lockdir}"
      return 0
    fi
    if bench_lock_is_stale "${lockdir}"; then
      if bench_reclaim_stale_lock "${lockdir}"; then
        continue
      fi
    fi
    sleep "${wait_sec}"
  done
}

bench_release_lock() {
  local lockdir="${1:-${_BENCH_HELD_LOCK}}"
  [ -n "${lockdir}" ] || return 0
  local self_pid
  self_pid=$(exec sh -c 'echo $PPID')
  if [ -d "${lockdir}" ]; then
    local owner_pid
    owner_pid=$(tr -d ' \t\r\n' < "${lockdir}/pid" 2>/dev/null || true)
    if [ -z "${owner_pid}" ] || [ "${owner_pid}" = "${self_pid}" ]; then
      rm -rf "${lockdir}" 2>/dev/null || true
    fi
  fi
  if [ "${_BENCH_HELD_LOCK}" = "${lockdir}" ]; then
    _BENCH_HELD_LOCK=""
  fi
  return 0
}

# 开跑前基线指纹校验：bench_fp_check <仓库根> <工程目录> <提交> <相对工程的文件1> [文件2 ...]
bench_fp_check() {
  local root="$1" proj="$2" rev="$3"
  shift 3
  local proj_rel="${BENCH_PROJ_REL:-03_再刷重制_Godot/01_Godot工程}"
  if [ "$#" -lt 1 ]; then
    printf '指纹校验失败：未提供文件列表\n' >&2
    return 3
  fi
  if ! git -C "${root}" rev-parse --verify "${rev}^{commit}" >/dev/null 2>&1; then
    printf '指纹校验失败：找不到提交 %s\n' "${rev}" >&2
    return 3
  fi
  if [ ! -f "${proj}/project.godot" ]; then
    printf '指纹校验失败：工程目录无效 %s\n' "${proj}" >&2
    return 3
  fi
  local f want got count=0
  for f in "$@"; do
    if [ ! -f "${proj}/${f}" ]; then
      printf '基线指纹不符：缺少文件 %s/%s\n' "${proj}" "${f}" >&2
      return 3
    fi
    if ! git -C "${root}" cat-file -e "${rev}:${proj_rel}/${f}" 2>/dev/null; then
      printf '基线指纹不符：提交 %s 中缺少 %s/%s\n' "${rev}" "${proj_rel}" "${f}" >&2
      return 3
    fi
    want=$(git -C "${root}" show "${rev}:${proj_rel}/${f}" | shasum -a 256 | cut -d' ' -f1)
    got=$(shasum -a 256 < "${proj}/${f}" | cut -d' ' -f1)
    if [ "${want}" != "${got}" ]; then
      printf '基线指纹不符：%s/%s ≠ %s\n' "${proj}" "${f}" "${rev}" >&2
      return 3
    fi
    count=$((count + 1))
  done
  printf '指纹通过：%s = %s（%d 份）\n' "${proj}" "${rev}" "${count}"
  return 0
}

# 单场运行 Godot（带 --audio-driver Dummy、独立临时 HOME、整机 ≤ 4 守卫、失效锁回收、全项失败检查）
# 用法：bench_run_godot --godot <bin> --proj <dir> --name <名> --scene <res://...> --log <日志> [--out <json>] [--allow-empty-out] [--no-script-error-check] [--no-vp-guard-check] [-- <场景参数…>]
bench_run_godot() {
  local godot_bin="" proj="" name="" scene="" log_path="" out_json=""
  local allow_empty_out=0 check_script_error=1 check_vp_guard=1
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --godot) godot_bin="$2"; shift 2 ;;
      --proj) proj="$2"; shift 2 ;;
      --name) name="$2"; shift 2 ;;
      --scene) scene="$2"; shift 2 ;;
      --log) log_path="$2"; shift 2 ;;
      --out) out_json="$2"; shift 2 ;;
      --allow-empty-out) allow_empty_out=1; shift ;;
      --no-script-error-check) check_script_error=0; shift ;;
      --no-vp-guard-check) check_vp_guard=0; shift ;;
      --) shift; break ;;
      *) printf '未知参数：%s\n' "$1" >&2; return 64 ;;
    esac
  done
  if [ -z "${godot_bin}" ] || [ -z "${proj}" ] || [ -z "${name}" ] || [ -z "${scene}" ] || [ -z "${log_path}" ]; then
    printf 'bench_run_godot 缺少必填参数（--godot/--proj/--name/--scene/--log）\n' >&2
    return 64
  fi
  if [ ! -x "${godot_bin}" ]; then
    printf '找不到可执行 Godot：%s\n' "${godot_bin}" >&2
    return 3
  fi
  mkdir -p "$(dirname "${log_path}")"
  if [ -n "${out_json}" ]; then
    mkdir -p "$(dirname "${out_json}")"
  fi

  local lockdir="${BENCH_LOCKDIR:-/tmp/xiyou_bench_godot_spawn.lock}"
  local max_godot poll_sec grace_sec tmp_home gpid rc
  max_godot=$(bench_max_godot)
  poll_sec="${BENCH_POLL_SEC:-5}"
  grace_sec="${BENCH_SPAWN_GRACE:-2}"
  tmp_home=$(mktemp -d)

  # 在子 shell 里执行，确保 EXIT/INT/TERM trap 不污染调用者并可靠释放锁和临时 HOME
  (
    set -euo pipefail
    _held=""
    _cleanup() {
      if [ -n "${_held}" ]; then
        bench_release_lock "${_held}"
        _held=""
      fi
      if [ -n "${tmp_home}" ] && [ -d "${tmp_home}" ]; then
        rm -rf "${tmp_home}" 2>/dev/null || true
      fi
    }
    trap _cleanup EXIT INT TERM

    bench_acquire_lock "${lockdir}"
    _held="${lockdir}"
    while true; do
      local gcnt
      gcnt=$(bench_godot_count)
      if [ "${gcnt}" -lt "${max_godot}" ]; then
        break
      fi
      sleep "${poll_sec}"
    done

    printf '[%s] START %s\n' "$(date '+%F %T')" "${name}"
    if [ -n "${out_json}" ]; then
      env HOME="${tmp_home}" "${godot_bin}" --headless --audio-driver Dummy --path "${proj}" \
        -s res://tests/test_main_loop.gd "${scene}" -- "$@" "--out=${out_json}" > "${log_path}" 2>&1 &
    else
      env HOME="${tmp_home}" "${godot_bin}" --headless --audio-driver Dummy --path "${proj}" \
        -s res://tests/test_main_loop.gd "${scene}" -- "$@" > "${log_path}" 2>&1 &
    fi
    gpid=$!

    if [ "${grace_sec}" != "0" ]; then
      if kill -0 "${gpid}" 2>/dev/null; then
        sleep "${grace_sec}"
      fi
    fi
    bench_release_lock "${lockdir}"
    _held=""

    rc=0
    wait "${gpid}" || rc=$?

    local err_cnt=0 vp_cnt=0
    if [ "${check_script_error}" -eq 1 ]; then
      err_cnt=$(grep -c "SCRIPT ERROR" "${log_path}" 2>/dev/null || true)
    fi
    if [ "${check_vp_guard}" -eq 1 ]; then
      vp_cnt=$(grep -Ec "VP_TEST_MODE\|.*isolated=true|VP_TEST_MODE_REFUSE" "${log_path}" 2>/dev/null || true)
    fi
    printf '[%s] DONE %s exit=%d err=%d vp_bad=%d\n' "$(date '+%F %T')" "${name}" "${rc}" "${err_cnt}" "${vp_cnt}"

    if [ "${rc}" -ne 0 ]; then
      printf '失败：%s 退出码 %d，见 %s\n' "${name}" "${rc}" "${log_path}" >&2
      exit "${rc}"
    fi
    if [ "${err_cnt}" -gt 0 ]; then
      printf '失败：%s 日志含 %d 条 SCRIPT ERROR，见 %s\n' "${name}" "${err_cnt}" "${log_path}" >&2
      exit 5
    fi
    if [ "${vp_cnt}" -gt 0 ]; then
      printf '失败：%s 测试模式未关闭（命中 %d 条 isolated=true/VP_TEST_MODE_REFUSE），见 %s\n' "${name}" "${vp_cnt}" "${log_path}" >&2
      exit 6
    fi
    if [ -n "${out_json}" ] && [ "${allow_empty_out}" -eq 0 ] && [ ! -s "${out_json}" ]; then
      printf '失败：%s 未写出非空结果 %s，见 %s\n' "${name}" "${out_json}" "${log_path}" >&2
      exit 4
    fi
  )
}

# 并行队列：bench_run_parallel <并发上限> <命令串1> [命令串2 ...]
# 每条命令串由当前 shell（bash）执行；任一子进程非零退出时立即停止派发后续任务，等已启动的收尾后返回非零。
bench_run_parallel() {
  local max_p="$1"
  shift
  local max_g
  max_g=$(bench_max_godot)
  case "${max_p}" in
    ''|*[!0-9]*) max_p=1 ;;
  esac
  if [ "${max_p}" -lt 1 ]; then
    max_p=1
  elif [ "${max_p}" -gt "${max_g}" ]; then
    max_p="${max_g}"
  fi

  local running="" running_n=0 fail_rc=0 fail_n=0
  local poll_step="${BENCH_QUEUE_POLL:-0.2}"

  _bench_reap_done() {
    local next_running="" rest="${running}" pid rrc
    running_n=0
    while [ -n "${rest}" ]; do
      pid="${rest%% *}"
      if [ "${pid}" = "${rest}" ]; then
        rest=""
      else
        rest="${rest#* }"
      fi
      if kill -0 "${pid}" 2>/dev/null; then
        if [ -z "${next_running}" ]; then
          next_running="${pid}"
        else
          next_running="${next_running} ${pid}"
        fi
        running_n=$((running_n + 1))
      else
        rrc=0
        wait "${pid}" || rrc=$?
        if [ "${rrc}" -ne 0 ]; then
          fail_n=$((fail_n + 1))
          if [ "${fail_rc}" -eq 0 ]; then
            fail_rc="${rrc}"
          fi
        fi
      fi
    done
    running="${next_running}"
  }

  local cmd
  for cmd in "$@"; do
    while [ "${running_n}" -ge "${max_p}" ]; do
      sleep "${poll_step}"
      _bench_reap_done
    done
    if [ "${fail_rc}" -ne 0 ]; then
      break
    fi
    bash -c "${cmd}" &
    local cpid=$!
    if [ -z "${running}" ]; then
      running="${cpid}"
    else
      running="${running} ${cpid}"
    fi
    running_n=$((running_n + 1))
    if [ "${max_p}" -eq 1 ]; then
      local s_rc=0
      wait "${cpid}" || s_rc=$?
      running=""
      running_n=0
      if [ "${s_rc}" -ne 0 ]; then
        fail_rc="${s_rc}"
        fail_n=$((fail_n + 1))
        break
      fi
    fi
  done

  # 等在途任务收尾，不遗留孤儿进程
  local rest="${running}" pid rrc
  while [ -n "${rest}" ]; do
    pid="${rest%% *}"
    if [ "${pid}" = "${rest}" ]; then
      rest=""
    else
      rest="${rest#* }"
    fi
    rrc=0
    wait "${pid}" || rrc=$?
    if [ "${rrc}" -ne 0 ]; then
      fail_n=$((fail_n + 1))
      if [ "${fail_rc}" -eq 0 ]; then
        fail_rc="${rrc}"
      fi
    fi
  done

  if [ "${fail_rc}" -ne 0 ]; then
    printf '[bench] 队列中止：%d 个子任务失败（首个退出码 %d）\n' "${fail_n}" "${fail_rc}" >&2
    return "${fail_rc}"
  fi
  return 0
}

# 直接命令行调用入口（供独立脚本或单步调试调用）
if [ -n "${BASH_VERSION:-}" ]; then
  if [ "${BASH_SOURCE[0]:-}" = "$0" ]; then
    set -euo pipefail
    sub="${1:-}"
    if [ -z "${sub}" ]; then
      printf '用法：量数公共.sh <godot-count|fp-check|run> [参数…]\n' >&2
      exit 64
    fi
    shift
    case "${sub}" in
      godot-count) bench_godot_count ;;
      fp-check) bench_fp_check "$@" ;;
      run) bench_run_godot "$@" ;;
      *) printf '未知子命令：%s\n' "${sub}" >&2; exit 64 ;;
    esac
  fi
fi
