#!/usr/bin/env bash
# T725 量数公共脚手架库（Bash 3.2 / Zsh 兼容；可 source 也可直接执行子命令）
# 提供：
#   1. 原子启动锁＋失效锁识别回收（被 kill -9 残留的死 PID 或超宽限期的空锁自动回收）
#   2. 整机 Godot 进程计数（严格用 pgrep -x Godot，不计 zsh/bash 外壳；pgrep 出错或预留目录不可枚举均按满/未知拒启）
#      ＋跨车道启动预留目录（${BENCH_LOCKDIR}.slots）：由即将 exec 为 Godot 的同 PID 子进程先原子落盘 godot_pid 并复检锁 token，
#      确保任何时刻（含慢启动竞态与 PID 提交前 kill -9 启动器）并发恒 ≤ 4；启动器异常退出时失效锁与死槽由下一次锁回收清理
#   3. 开跑前基线指纹校验（支持 git 提交对比，变量全部花括号展开，避免 macOS Bash 3.2 UTF-8 误读）
#   4. 单场 Godot 执行（强制 --headless --audio-driver Dummy 与独立临时 HOME；--out 必须是本次新写出的普通文件，
#      走本次专用暂存路径，严格校验非空普通文件且 JSON 可解析后经 os.replace 精确原子发布，目标为目录时拒绝并非零退出）
#   5. 并行队列调度（任一子进程失败即停止派新活、等在途结束、返回非零退出码，绝不伪造 ALL_DONE）
#
# 常用环境变量（测试可覆盖）：
#   BENCH_LOCKDIR           启动锁目录（默认 /tmp/xiyou_bench_godot_spawn.lock；预留目录为其 .slots）
#   BENCH_MAX_GODOT         整机 Godot 上限（默认 4，最大 4）
#   BENCH_POLL_SEC          等槽轮询间隔秒（默认 5）
#   BENCH_PGREP_MAX_RETRIES pgrep 查询出错时最大连续重试次数（默认 3，超出后非零退出拒绝启动）
#   BENCH_PGREP_RETRY_SEC   pgrep 查询出错时重试等待秒（默认：BENCH_POLL_SEC<1 时取之，否则 1）
#   BENCH_LOCK_WAIT_SEC     等锁重试间隔秒（默认 1）
#   BENCH_LOCK_INIT_GRACE   无 pid 文件的空锁／未写 godot_pid 的孤儿预留判失效宽限秒（默认 5）
#   BENCH_PROJ_REL          指纹校验时工程相对仓库根路径（默认 03_再刷重制_Godot/01_Godot工程）

_BENCH_HELD_LOCK=""
_BENCH_HELD_TOKEN=""
_BENCH_LOCK_SEQ=0

# 输出整机 Godot PID 列表（每行一个正整数）。
# pgrep 退出码 1 表示无匹配（正常返回 0、空输出）；其余非零退出码或输出含非数字均视为查询故障并返回非零。
bench_godot_pids() {
  local out rc=0
  out=$(pgrep -x Godot 2>/dev/null) || rc=$?
  if [ "${rc}" -eq 1 ]; then
    return 0
  fi
  if [ "${rc}" -ne 0 ]; then
    printf '[bench] pgrep -x Godot 查询失败（exit=%d）\n' "${rc}" >&2
    return "${rc}"
  fi
  [ -n "${out}" ] || return 0
  local line
  while IFS= read -r line; do
    [ -n "${line}" ] || continue
    case "${line}" in
      *[!0-9]*)
        printf '[bench] pgrep -x Godot 输出异常：%s\n' "${line}" >&2
        return 2
        ;;
    esac
    printf '%s\n' "${line}"
  done <<EOF
${out}
EOF
  return 0
}

bench_godot_count() {
  local pids rc=0
  pids=$(bench_godot_pids) || rc=$?
  if [ "${rc}" -ne 0 ]; then
    return "${rc}"
  fi
  if [ -z "${pids}" ]; then
    printf '0\n'
    return 0
  fi
  local line cnt=0
  while IFS= read -r line; do
    [ -n "${line}" ] || continue
    cnt=$((cnt + 1))
  done <<EOF
${pids}
EOF
  printf '%d\n' "${cnt}"
  return 0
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
  local st
  st=$(ps -o stat= -p "${pid}" 2>/dev/null | tr -d ' \t\r\n' || true)
  if [ -n "${st}" ]; then
    case "${st}" in
      Z*) return 1 ;;
      *) return 0 ;;
    esac
  fi
  kill -0 "${pid}" 2>/dev/null && return 0
  return 1
}

_bench_slot_dir() {
  local lockdir="${1:-${BENCH_LOCKDIR:-/tmp/xiyou_bench_godot_spawn.lock}}"
  printf '%s.slots\n' "${lockdir}"
}

# 内部工具：扫描并（可选）回收预留槽目录。
# 参数：<mode: count|reclaim> <slotdir> <grace> [visible_pids_newline_or_stale_pid]
# mode=count：向 stdout 输出未在 visible_pids 中且仍活跃的预留槽数；若预留目录不可枚举/不可读/异常则返回 10。
# mode=reclaim：清理已确认失效的残留槽（绝不删 godot_pid 仍存活的槽）；若预留目录不可读则静默返回 0（由 count 拒启）。
_bench_slot_helper() {
  local mode="$1" slotdir="$2" grace="$3" extra_arg="${4:-}"
  if ! command -v python3 >/dev/null 2>&1; then
    if [ "${mode}" = "count" ]; then
      printf '[bench] 缺少 python3，无法安全枚举预留槽目录：%s\n' "${slotdir}" >&2
      return 10
    fi
    return 0
  fi
  python3 - "${mode}" "${slotdir}" "${grace}" "${extra_arg}" <<'PY'
import errno
import os
import stat
import subprocess
import sys
import time

mode, slotdir, grace_raw, extra_arg = sys.argv[1:5]
try:
    grace = max(0, int(grace_raw))
except ValueError:
    grace = 5

def pid_alive(pid: int) -> bool:
    if pid <= 0:
        return False
    try:
        r = subprocess.run(
            ['ps', '-o', 'stat=', '-p', str(pid)],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=5,
        )
        st = (r.stdout or '').strip()
        if st:
            return not st.startswith('Z')
    except Exception:
        pass
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    except OSError:
        return False

def parse_slot(text: str):
    owner = None
    gpid = None
    for ln in text.splitlines():
        if ln.startswith('owner_pid='):
            v = ln[len('owner_pid='):].strip()
            if v.isdigit() and int(v) > 0:
                owner = int(v)
        elif ln.startswith('godot_pid='):
            v = ln[len('godot_pid='):].strip()
            if v.isdigit() and int(v) > 0:
                gpid = int(v)
    return owner, gpid

def safe_unlink(path: str):
    try:
        os.unlink(path)
    except OSError:
        pass

try:
    st_dir = os.lstat(slotdir)
except FileNotFoundError:
    if mode == 'count':
        print('0')
    sys.exit(0)
except OSError as exc:
    if mode == 'count':
        sys.stderr.write(f'[bench] 预留槽目录无法访问：{slotdir}（{exc}）\n')
        sys.exit(10)
    sys.exit(0)

if not stat.S_ISDIR(st_dir.st_mode):
    if mode == 'count':
        sys.stderr.write(f'[bench] 预留槽路径不是目录：{slotdir}\n')
        sys.exit(10)
    sys.exit(0)

if not os.access(slotdir, os.R_OK | os.X_OK):
    if mode == 'count':
        sys.stderr.write(f'[bench] 预留槽目录无读取或遍历权限：{slotdir}\n')
        sys.exit(10)
    sys.exit(0)

try:
    names = os.listdir(slotdir)
except OSError as exc:
    if mode == 'count':
        sys.stderr.write(f'[bench] 预留槽目录不可枚举：{slotdir}（{exc}）\n')
        sys.exit(10)
    sys.exit(0)

visible_pids = set()
stale_owner = None
if mode == 'count':
    for ln in extra_arg.splitlines():
        ln = ln.strip()
        if ln.isdigit() and int(ln) > 0:
            visible_pids.add(int(ln))
elif extra_arg.strip().isdigit():
    stale_owner = int(extra_arg.strip())

now = time.time()
extra_gpids = set()
extra_other = 0

for name in names:
    if not name.startswith('slot_'):
        continue
    full = os.path.join(slotdir, name)
    if name.endswith('.tmp'):
        try:
            st_tmp = os.lstat(full)
        except FileNotFoundError:
            continue
        except OSError as exc:
            if mode == 'count':
                sys.stderr.write(f'[bench] 无法读取预留槽临时文件：{full}（{exc}）\n')
                sys.exit(10)
            continue
        if not stat.S_ISREG(st_tmp.st_mode):
            continue
        tmp_owner, tmp_gpid = None, None
        try:
            with open(full, 'r', encoding='utf-8', errors='replace') as fh:
                tmp_owner, tmp_gpid = parse_slot(fh.read())
        except FileNotFoundError:
            continue
        except OSError:
            pass
        if tmp_gpid is not None and not pid_alive(tmp_gpid):
            safe_unlink(full)
        elif tmp_gpid is None and (
            (stale_owner is not None and tmp_owner == stale_owner)
            or (tmp_owner is not None and not pid_alive(tmp_owner))
            or (now - st_tmp.st_mtime >= grace)
        ):
            safe_unlink(full)
        continue

    try:
        st_f = os.lstat(full)
    except FileNotFoundError:
        continue
    except OSError as exc:
        if mode == 'count':
            sys.stderr.write(f'[bench] 无法访问预留槽文件：{full}（{exc}）\n')
            sys.exit(10)
        continue
    if not stat.S_ISREG(st_f.st_mode):
        if mode == 'count':
            sys.stderr.write(f'[bench] 预留槽项不是普通文件：{full}\n')
            sys.exit(10)
        continue

    try:
        with open(full, 'r', encoding='utf-8', errors='replace') as fh:
            content = fh.read()
    except FileNotFoundError:
        continue
    except OSError as exc:
        if mode == 'count':
            sys.stderr.write(f'[bench] 预留槽文件不可读：{full}（{exc}）\n')
            sys.exit(10)
        continue

    s_owner, s_gpid = parse_slot(content)
    if s_gpid is not None:
        if pid_alive(s_gpid):
            if mode == 'count' and s_gpid not in visible_pids:
                extra_gpids.add(s_gpid)
        else:
            safe_unlink(full)
    elif s_owner is not None and pid_alive(s_owner):
        if mode == 'count':
            extra_other += 1
    else:
        if (stale_owner is not None and s_owner == stale_owner) or (now - st_f.st_mtime >= grace):
            safe_unlink(full)
        elif mode == 'count':
            extra_other += 1

if mode == 'count':
    print(len(extra_gpids) + extra_other)
PY
}

# 统计「整机可见 Godot 进程 ∪ 跨车道活跃启动预留」的去重总数（应在持 lockdir 期间调用）。
# 若 pgrep -x Godot 出错或预留目录不可枚举/不可读，均返回非零（绝不把未知当 0）；已退出的预留槽位自动清理。
bench_effective_godot_count() {
  local lockdir="${1:-${BENCH_LOCKDIR:-/tmp/xiyou_bench_godot_spawn.lock}}"
  local pids rc=0
  pids=$(bench_godot_pids) || rc=$?
  if [ "${rc}" -ne 0 ]; then
    return "${rc}"
  fi

  local visible=0 line
  if [ -n "${pids}" ]; then
    while IFS= read -r line; do
      [ -n "${line}" ] || continue
      visible=$((visible + 1))
    done <<EOF
${pids}
EOF
  fi

  local slotdir grace extra=0 src=0
  slotdir=$(_bench_slot_dir "${lockdir}")
  grace="${BENCH_LOCK_INIT_GRACE:-5}"
  extra=$(_bench_slot_helper count "${slotdir}" "${grace}" "${pids}") || src=$?
  if [ "${src}" -ne 0 ]; then
    return "${src}"
  fi
  case "${extra}" in
    ''|*[!0-9]*)
      printf '[bench] 预留槽计数输出异常：%s\n' "${extra}" >&2
      return 10
      ;;
  esac

  printf '%d\n' "$((visible + extra))"
  return 0
}

# 严格校验 JSON 文件（存在、普通文件、非空、合法 UTF-8 且严格 RFC JSON，不接受 NaN/Infinity）
bench_validate_json() {
  local json_path="$1"
  if [ -L "${json_path}" ] || [ ! -f "${json_path}" ] || [ ! -s "${json_path}" ]; then
    return 4
  fi
  if ! command -v python3 >/dev/null 2>&1; then
    printf '[bench] 缺少 python3，无法校验 JSON：%s\n' "${json_path}" >&2
    return 8
  fi
  python3 - "${json_path}" <<'PY'
import json, os, stat, sys
p = sys.argv[1]
try:
    st = os.lstat(p)
except OSError as exc:
    sys.stderr.write(f'[bench] 无法读取输出文件：{p}（{exc}）\n')
    sys.exit(4)
if not stat.S_ISREG(st.st_mode) or st.st_size <= 0:
    sys.stderr.write(f'[bench] 输出不是非空普通文件：{p}\n')
    sys.exit(4)
def _reject_const(c):
    raise ValueError(f'non-standard JSON constant: {c}')
try:
    with open(p, 'r', encoding='utf-8') as fh:
        json.load(fh, parse_constant=_reject_const)
except Exception as exc:
    sys.stderr.write(f'[bench] JSON 解析失败：{p}（{exc}）\n')
    sys.exit(8)
PY
}

# 精确原子发布本次新写出的普通文件到目标路径；目标为目录（或指向目录的符号链接）时拒绝并非零退出
bench_publish_file() {
  local src_path="$1" dst_path="$2"
  if ! command -v python3 >/dev/null 2>&1; then
    printf '[bench] 缺少 python3，无法原子发布输出文件：%s\n' "${dst_path}" >&2
    return 4
  fi
  python3 - "${src_path}" "${dst_path}" <<'PY'
import os, stat, sys

src, dst = sys.argv[1], sys.argv[2]
try:
    st_src = os.lstat(src)
except OSError as exc:
    sys.stderr.write(f'[bench] 暂存输出不存在或无法读取：{src}（{exc}）\n')
    sys.exit(4)
if not stat.S_ISREG(st_src.st_mode):
    sys.stderr.write(f'[bench] 暂存输出不是普通文件：{src}\n')
    sys.exit(4)
if os.path.isdir(dst):
    sys.stderr.write(f'[bench] 输出目标是目录而非普通文件，拒绝发布：{dst}\n')
    sys.exit(4)
try:
    os.replace(src, dst)
except OSError as exc:
    sys.stderr.write(f'[bench] 原子发布输出失败：{src} -> {dst}（{exc}）\n')
    sys.exit(4)
try:
    st_dst = os.lstat(dst)
except OSError as exc:
    sys.stderr.write(f'[bench] 发布后核验目标失败：{dst}（{exc}）\n')
    sys.exit(4)
if not stat.S_ISREG(st_dst.st_mode) or (st_dst.st_dev, st_dst.st_ino) != (st_src.st_dev, st_src.st_ino):
    sys.stderr.write(f'[bench] 发布后目标不是本次新写出的普通文件：{dst}\n')
    sys.exit(4)
PY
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
    local stale_pid slotdir grace
    stale_pid=$(tr -d ' \t\r\n' < "${lockdir}/pid" 2>/dev/null || true)
    printf '[bench] 回收失效锁：%s（残留 pid=%s）\n' "${lockdir}" "${stale_pid:-空}" >&2
    rm -rf "${lockdir}" 2>/dev/null || true
    slotdir=$(_bench_slot_dir "${lockdir}")
    grace="${BENCH_LOCK_INIT_GRACE:-5}"
    _bench_slot_helper reclaim "${slotdir}" "${grace}" "${stale_pid}" || true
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
      _BENCH_LOCK_SEQ=$(( ${_BENCH_LOCK_SEQ:-0} + 1 ))
      local lock_token="${self_pid}_$(date +%s)_${_BENCH_LOCK_SEQ}_${RANDOM:-0}"
      printf '%s\n' "${lock_token}" > "${lockdir}/token.tmp.${self_pid}" 2>/dev/null || true
      mv -f "${lockdir}/token.tmp.${self_pid}" "${lockdir}/token" 2>/dev/null || printf '%s\n' "${lock_token}" > "${lockdir}/token"
      printf '%s\n' "${self_pid}" > "${lockdir}/pid.tmp.${self_pid}" 2>/dev/null || true
      mv -f "${lockdir}/pid.tmp.${self_pid}" "${lockdir}/pid" 2>/dev/null || printf '%s\n' "${self_pid}" > "${lockdir}/pid"
      _BENCH_HELD_LOCK="${lockdir}"
      _BENCH_HELD_TOKEN="${lock_token}"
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
    local owner_pid cur_tok
    owner_pid=$(tr -d ' \t\r\n' < "${lockdir}/pid" 2>/dev/null || true)
    cur_tok=$(tr -d ' \t\r\n' < "${lockdir}/token" 2>/dev/null || true)
    if [ -z "${owner_pid}" ] || [ "${owner_pid}" = "${self_pid}" ]; then
      if [ -z "${_BENCH_HELD_TOKEN}" ] || [ -z "${cur_tok}" ] || [ "${cur_tok}" = "${_BENCH_HELD_TOKEN}" ]; then
        rm -rf "${lockdir}" 2>/dev/null || true
      fi
    fi
  fi
  if [ "${_BENCH_HELD_LOCK}" = "${lockdir}" ]; then
    _BENCH_HELD_LOCK=""
    _BENCH_HELD_TOKEN=""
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
  local out_dir="" out_base="" out_abs=""
  if [ -n "${out_json}" ]; then
    case "${out_json}" in
      */|.|..)
        printf '失败：%s 输出目标必须是普通文件路径，不能是目录：%s\n' "${name}" "${out_json}" >&2
        return 4
        ;;
    esac
    if [ -d "${out_json}" ]; then
      printf '失败：%s 输出目标是目录而非普通文件：%s\n' "${name}" "${out_json}" >&2
      return 4
    fi
    local raw_out_dir
    raw_out_dir=$(dirname "${out_json}")
    if ! mkdir -p "${raw_out_dir}" 2>/dev/null; then
      printf '失败：%s 无法创建输出父目录：%s\n' "${name}" "${raw_out_dir}" >&2
      return 4
    fi
    out_dir=$(cd "${raw_out_dir}" && pwd)
    out_base=$(basename "${out_json}")
    out_abs="${out_dir}/${out_base}"
    if [ -d "${out_abs}" ]; then
      printf '失败：%s 输出目标是目录而非普通文件：%s\n' "${name}" "${out_abs}" >&2
      return 4
    fi
  fi

  local lockdir="${BENCH_LOCKDIR:-/tmp/xiyou_bench_godot_spawn.lock}"
  local slotdir
  slotdir=$(_bench_slot_dir "${lockdir}")
  local max_godot poll_sec pgrep_max_retries pgrep_retry_sec tmp_home gpid rc
  max_godot=$(bench_max_godot)
  poll_sec="${BENCH_POLL_SEC:-5}"
  pgrep_max_retries="${BENCH_PGREP_MAX_RETRIES:-3}"
  case "${pgrep_max_retries}" in
    ''|*[!0-9]*) pgrep_max_retries=3 ;;
  esac
  pgrep_retry_sec="${BENCH_PGREP_RETRY_SEC:-}"
  if [ -z "${pgrep_retry_sec}" ]; then
    case "${poll_sec}" in
      0.*) pgrep_retry_sec="${poll_sec}" ;;
      *) pgrep_retry_sec="1" ;;
    esac
  fi
  tmp_home=$(mktemp -d)

  # 在子 shell 里执行，确保 EXIT/INT/TERM trap 不污染调用者并可靠释放锁、预留槽、暂存目录和临时 HOME
  (
    set -euo pipefail
    local self_pid
    self_pid=$(exec sh -c 'echo $PPID')
    _held=""
    _slot_file=""
    gpid=""
    stage_dir=""
    stage_out=""
    if [ -n "${out_abs}" ]; then
      stage_dir=$(mktemp -d "${out_dir}/.bench_stage_${self_pid}_XXXXXX")
      stage_out="${stage_dir}/${out_base}"
    fi
    _cleanup() {
      if [ -n "${_slot_file}" ]; then
        if [ -z "${gpid}" ] || ! _bench_pid_alive "${gpid}"; then
          rm -f "${_slot_file}" "${_slot_file}.tmp" 2>/dev/null || true
        fi
        _slot_file=""
      fi
      if [ -n "${_held}" ]; then
        bench_release_lock "${_held}"
        _held=""
      fi
      if [ -n "${stage_dir}" ] && [ -d "${stage_dir}" ]; then
        rm -rf "${stage_dir}" 2>/dev/null || true
      fi
      if [ -n "${tmp_home}" ] && [ -d "${tmp_home}" ]; then
        rm -rf "${tmp_home}" 2>/dev/null || true
      fi
    }
    trap _cleanup EXIT INT TERM

    local pgrep_err_n=0
    while true; do
      bench_acquire_lock "${lockdir}"
      _held="${lockdir}"

      local gcnt="" grc=0
      gcnt=$(bench_effective_godot_count "${lockdir}") || grc=$?
      if [ "${grc}" -ne 0 ]; then
        bench_release_lock "${lockdir}"
        _held=""
        pgrep_err_n=$((pgrep_err_n + 1))
        if [ "${pgrep_err_n}" -gt "${pgrep_max_retries}" ]; then
          printf '失败：%s 并发计数查询（pgrep 或预留目录）连续失败 %d 次（最后退出码 %d），拒绝启动\n' \
            "${name}" "${pgrep_err_n}" "${grc}" >&2
          exit 9
        fi
        sleep "${pgrep_retry_sec}"
        continue
      fi
      pgrep_err_n=0

      if [ "${gcnt}" -lt "${max_godot}" ]; then
        if ! mkdir -p "${slotdir}" 2>/dev/null || [ ! -d "${slotdir}" ] || [ ! -r "${slotdir}" ] || [ ! -w "${slotdir}" ] || [ ! -x "${slotdir}" ]; then
          bench_release_lock "${lockdir}"
          _held=""
          printf '失败：%s 预留槽目录不可用（不可创建或无读写遍历权限）：%s\n' "${name}" "${slotdir}" >&2
          exit 9
        fi
        local lock_token="${_BENCH_HELD_TOKEN:-}"
        if [ -z "${lock_token}" ]; then
          lock_token=$(tr -d ' \t\r\n' < "${lockdir}/token" 2>/dev/null || true)
        fi
        if [ -z "${lock_token}" ]; then
          bench_release_lock "${lockdir}"
          _held=""
          printf '失败：%s 启动锁缺少 token，拒绝启动\n' "${name}" >&2
          exit 9
        fi

        # 由即将 exec 为 Godot 的同一 PID 子进程先原子落盘 godot_pid=$$ 到预留槽并复检锁 token，
        # 确认启动锁仍归本轮持有后才 exec Godot：消除「已启动 Godot 但 PID 尚未提交」窗口。
        printf '[%s] START %s\n' "$(date '+%F %T')" "${name}"
        /bin/sh -c '
          set -eu
          t_slotdir="$1"; t_lockdir="$2"; t_owner="$3"; t_token="$4"
          t_home="$5"; t_godot="$6"; t_proj="$7"; t_scene="$8"; t_stage_out="$9"
          shift 9
          t_pid="$$"
          t_sf="${t_slotdir}/slot_${t_pid}_${t_token}"
          t_tmp="${t_sf}.tmp"
          cur_tok=$(tr -d " \t\r\n" < "${t_lockdir}/token" 2>/dev/null || true)
          if [ "${cur_tok}" != "${t_token}" ]; then
            printf "[bench] 启动锁已易主，中止启动（pid=%s）\n" "${t_pid}" >&2
            exit 137
          fi
          printf "owner_pid=%s\ngodot_pid=%s\nlock_token=%s\n" "${t_owner}" "${t_pid}" "${t_token}" > "${t_tmp}"
          mv -f "${t_tmp}" "${t_sf}"
          cur_tok=$(tr -d " \t\r\n" < "${t_lockdir}/token" 2>/dev/null || true)
          if [ "${cur_tok}" != "${t_token}" ]; then
            rm -f "${t_sf}" "${t_tmp}" 2>/dev/null || true
            printf "[bench] 预留槽提交时启动锁已失效，中止启动（pid=%s）\n" "${t_pid}" >&2
            exit 137
          fi
          printf "%s\n" "${t_pid}" > "${t_lockdir}/committed_${t_pid}" 2>/dev/null || true
          if [ -n "${t_stage_out}" ]; then
            HOME="${t_home}" exec "${t_godot}" --headless --audio-driver Dummy --path "${t_proj}" \
              -s res://tests/test_main_loop.gd "${t_scene}" -- ${1+"$@"} "--out=${t_stage_out}"
          else
            HOME="${t_home}" exec "${t_godot}" --headless --audio-driver Dummy --path "${t_proj}" \
              -s res://tests/test_main_loop.gd "${t_scene}" -- ${1+"$@"}
          fi
        ' bench_trampoline \
          "${slotdir}" "${lockdir}" "${self_pid}" "${lock_token}" \
          "${tmp_home}" "${godot_bin}" "${proj}" "${scene}" "${stage_out}" \
          ${1+"$@"} > "${log_path}" 2>&1 &
        gpid=$!
        _slot_file="${slotdir}/slot_${gpid}_${lock_token}"

        while [ ! -f "${lockdir}/committed_${gpid}" ]; do
          if ! _bench_pid_alive "${gpid}"; then
            break
          fi
          sleep 0.02
        done

        bench_release_lock "${lockdir}"
        _held=""
        break
      fi

      bench_release_lock "${lockdir}"
      _held=""
      sleep "${poll_sec}"
    done

    rc=0
    wait "${gpid}" || rc=$?
    if [ -n "${_slot_file}" ]; then
      rm -f "${_slot_file}" "${_slot_file}.tmp" 2>/dev/null || true
      _slot_file=""
    fi

    local err_cnt=0 vp_cnt=0
    if [ "${check_script_error}" -eq 1 ]; then
      err_cnt=$(grep -c "SCRIPT ERROR" "${log_path}" 2>/dev/null || true)
      err_cnt="${err_cnt:-0}"
    fi
    if [ "${check_vp_guard}" -eq 1 ]; then
      vp_cnt=$(grep -Ec "VP_TEST_MODE\|.*isolated=true|VP_TEST_MODE_REFUSE" "${log_path}" 2>/dev/null || true)
      vp_cnt="${vp_cnt:-0}"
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
    if [ -n "${out_abs}" ]; then
      if [ "${allow_empty_out}" -eq 0 ]; then
        if [ -L "${stage_out}" ] || [ ! -f "${stage_out}" ] || [ ! -s "${stage_out}" ]; then
          printf '失败：%s 本次运行未写出非空普通文件结果 %s，见 %s\n' "${name}" "${out_abs}" "${log_path}" >&2
          exit 4
        fi
        local jrc=0
        bench_validate_json "${stage_out}" || jrc=$?
        if [ "${jrc}" -ne 0 ]; then
          printf '失败：%s 结果不是合法 JSON（目标 %s），见 %s\n' "${name}" "${out_abs}" "${log_path}" >&2
          exit "${jrc}"
        fi
        local prc=0
        bench_publish_file "${stage_out}" "${out_abs}" || prc=$?
        if [ "${prc}" -ne 0 ]; then
          printf '失败：%s 发布结果到 %s 失败，见 %s\n' "${name}" "${out_abs}" "${log_path}" >&2
          exit "${prc}"
        fi
      else
        if [ -d "${out_abs}" ]; then
          printf '失败：%s 输出目标是目录而非普通文件：%s\n' "${name}" "${out_abs}" >&2
          exit 4
        fi
        if [ -e "${stage_out}" ] || [ -L "${stage_out}" ]; then
          if [ -L "${stage_out}" ] || [ ! -f "${stage_out}" ]; then
            printf '失败：%s 本次写出的暂存结果不是普通文件：%s\n' "${name}" "${out_abs}" >&2
            exit 4
          fi
          if [ -s "${stage_out}" ]; then
            local jrc=0
            bench_validate_json "${stage_out}" || jrc=$?
            if [ "${jrc}" -ne 0 ]; then
              printf '失败：%s 结果不是合法 JSON（目标 %s），见 %s\n' "${name}" "${out_abs}" "${log_path}" >&2
              exit "${jrc}"
            fi
          fi
          local prc=0
          bench_publish_file "${stage_out}" "${out_abs}" || prc=$?
          if [ "${prc}" -ne 0 ]; then
            printf '失败：%s 发布结果到 %s 失败，见 %s\n' "${name}" "${out_abs}" "${log_path}" >&2
            exit "${prc}"
          fi
        fi
      fi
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
    if [ "${running_n}" -gt 0 ]; then
      _bench_reap_done
    fi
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
      printf '用法：量数公共.sh <godot-count|fp-check|validate-json|run> [参数…]\n' >&2
      exit 64
    fi
    shift
    case "${sub}" in
      godot-count) bench_godot_count ;;
      effective-count) bench_effective_godot_count "$@" ;;
      fp-check) bench_fp_check "$@" ;;
      validate-json) bench_validate_json "$@" ;;
      run) bench_run_godot "$@" ;;
      *) printf '未知子命令：%s\n' "${sub}" >&2; exit 64 ;;
    esac
  fi
fi
