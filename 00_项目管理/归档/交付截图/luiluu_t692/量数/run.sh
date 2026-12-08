#!/usr/bin/env bash
# T692：抗性矩阵与 35/36 层重标量数（与 T536／T527／T501 同口径：D271 五档基准队，C 三阵容、A/B/D 各一阵容，种子 1～3，max-turns 25［A 35］，不带神器）
# T725 改用公共量数脚本（07_开发环境/量数公共.sh）：
#   - 失效锁自动回收、整机 Godot 计数严格用 pgrep -x Godot（上限 4，不计 zsh/bash 外壳）
#   - 开跑前校验基线指纹、每进程独立临时 HOME、--audio-driver Dummy、T689 护栏
#   - 任一子进程失败（非零退出／SCRIPT ERROR／VP_TEST_MODE 未隔离／缺 JSON）即非零退出，不再打印 ALL_DONE
set -euo pipefail
TAG="${1:?用法：run.sh <标签> [附加参数…]}"
shift
ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
BENCH_LIB="${ROOT}/03_再刷重制_Godot/07_开发环境/量数公共.sh"
# shellcheck source=../../../../../03_再刷重制_Godot/07_开发环境/量数公共.sh
source "${BENCH_LIB}"

GODOT="${BENCH_GODOT:-${ROOT}/03_再刷重制_Godot/07_开发环境/godot}"
PROJ="${ROOT}/03_再刷重制_Godot/01_Godot工程"
OUT="${T692_OUT:-$(cd "$(dirname "$0")" && pwd)/${TAG}}"
mkdir -p "${OUT}"

# 开跑前校验基线指纹（默认对当前 HEAD）
BENCH_REV="${BENCH_REV:-HEAD}"
FP_FILES=(
  modes/xiyou/core/damage.gd
  modes/xiyou/core/tianqi_horsemen.gd
  tests/virtual_player/t536_resist_bench.gd
)
bench_fp_check "${ROOT}" "${PROJ}" "${BENCH_REV}" "${FP_FILES[@]}"

FLOORS_STR="${FLOORS:-31 32 33 34 35 36}"
TPLS_STR="${TPLS:-C A B D}"
LNS="${LNS:-war,famine,death,plague}"
SEEDS="${SEEDS:-1,2,3}"
P_LIM="${P:-1}"
case "${P_LIM}" in
  ''|*[!0-9]*) P_LIM=1 ;;
esac
[ "${P_LIM}" -lt 1 ] && P_LIM=1
[ "${P_LIM}" -gt 2 ] && P_LIM=2

# 拼装附加参数（安全转义每个参数，避免空参数或空格破坏）
extra_q=""
for arg in "$@"; do
  extra_q="${extra_q} $(printf '%q' "${arg}")"
done

cmds=()
for t in ${TPLS_STR}; do
  for f in ${FLOORS_STR}; do
    n="${TEAMS_OVERRIDE:-1}"
    if [ -z "${TEAMS_OVERRIDE:-}" ] && [ "${t}" = "C" ]; then
      n=3
    fi
    mt="${MAX_TURNS_OVERRIDE:-25}"
    if [ -z "${MAX_TURNS_OVERRIDE:-}" ] && [ "${t}" = "A" ]; then
      mt=35
    fi
    cmd=$(printf '%q run --godot %q --proj %q --name %q --scene %q --log %q --out %q -- --templates=%s --floors=%s --lines=%q --teams=%s --seeds=%s --artifact=none --max-turns=%s' \
      "${BENCH_LIB}" "${GODOT}" "${PROJ}" "${t}_${f}" \
      "res://tests/virtual_player/t536_resist_bench.tscn" \
      "${OUT}/${t}_${f}.log" "${OUT}/${t}_${f}.json" \
      "${t}" "${f}" "${LNS}" "${n}" "${SEEDS}" "${mt}")
    cmd="${cmd}${extra_q}"
    cmds+=("${cmd}")
  done
done

if [ "${#cmds[@]}" -eq 0 ]; then
  printf 'T692 run.sh：没有待跑任务（TPLS=%s FLOORS=%s）\n' "${TPLS_STR}" "${FLOORS_STR}" >&2
  exit 2
fi

bench_run_parallel "${P_LIM}" "${cmds[@]}"
echo "ALL_DONE"
