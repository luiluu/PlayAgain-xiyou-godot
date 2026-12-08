#!/usr/bin/env bash
# T678 返修 R1 量数一键复现（T725 改用 07_开发环境/量数公共.sh）
# 所有 Godot 带 --audio-driver Dummy、每进程独立临时 HOME、测试模式由脚手架护栏关；
# 整机 Godot 计数严格用 pgrep -x Godot（满 4 个就排队），带失效锁回收；任一步失败即非零退出，不再打印 ALL DONE。
# 用法：run_r1.sh <改前工程目录（4f06781e0 的 01_Godot工程，即 T526 夹阶：心之钢 5 阶／狂妄 1 阶／头顶 30%）>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
BENCH_LIB="${ROOT}/03_再刷重制_Godot/07_开发环境/量数公共.sh"
# shellcheck source=../../../../../03_再刷重制_Godot/07_开发环境/量数公共.sh
source "${BENCH_LIB}"

GODOT="${BENCH_GODOT:-${ROOT}/03_再刷重制_Godot/07_开发环境/godot}"
POST="${ROOT}/03_再刷重制_Godot/01_Godot工程"
PRE="${1:?改前工程目录}"
OUT="${T678_OUT:-$(cd "$(dirname "$0")" && pwd)}"
mkdir -p "${OUT}"

D271="res://tests/virtual_player/t438_d271_benchmark.tscn"
SLOT="res://tests/virtual_player/t678_growth_artifact_bench.tscn"

# 开跑前校验改前／改后基线指纹（变量全部用 ${rev} 花括号展开，避免 macOS Bash 3.2 UTF-8 误读）
BASE_REV="${BASE_REV:-4f06781e0}"
POST_REV="${POST_REV:-HEAD}"
FP_FILES=(
  modes/xiyou/tianqi_data/gear_table.json
  modes/xiyou/core/tianqi_gear.gd
  modes/xiyou/core/heartsteel.gd
  modes/xiyou/core/hubris.gd
  modes/xiyou/core/demon_crown.gd
)
bench_fp_check "${ROOT}" "${PRE}" "${BASE_REV}" "${FP_FILES[@]}"
bench_fp_check "${ROOT}" "${POST}" "${POST_REV}" "${FP_FILES[@]}"

run() {  # run <工程> <名> <场景> <参数…>
  local proj="$1" name="$2" scene="$3"
  shift 3
  bench_run_godot \
    --godot "${GODOT}" \
    --proj "${proj}" \
    --name "${name}" \
    --scene "${scene}" \
    --log "${OUT}/${name}.log" \
    --out "${OUT}/${name}.json" \
    -- "$@"
}

SEEDS="${SEEDS:-1,2,3}"
SLOT_FLOORS="${SLOT_FLOORS:-30 31}"
SLOT_MAX_TURNS="${SLOT_MAX_TURNS:-50}"
D271_MODES="${D271_MODES:-post_cap pre_cap}"
D271_TPLS="${D271_TPLS:-A B C D}"
D271_FLOORS="${D271_FLOORS:-31-36}"
D271_LINES="${D271_LINES:-war,famine,death,plague}"

# 1. P2-2 扬名实打权重（逐下记账）：C 档同格，30 层与 31 层，空栏／狂妄 10 阶／无我 10 阶，种子 1～3
if [ "${SKIP_SLOT:-0}" != "1" ]; then
  for fl in ${SLOT_FLOORS}; do
    run "${POST}" "slot_C${fl}_dps" "${SLOT}" \
      --mode=slot --slot-tpl=C --slot-floor="${fl}" --slot-line=war --side=dps \
      --keys=hubris_10,ataraxia_10 --seeds="${SEEDS}" --max-turns="${SLOT_MAX_TURNS}"
  done
fi

# 2. P2-1 D271 五档基准队（模板 A～D 各取第 1 支合法阵容）31～36 层，35／36 层四线全跑，种子 1～3
if [ "${SKIP_D271:-0}" != "1" ]; then
  for mode in ${D271_MODES}; do
    case "${mode}" in
      post_cap) proj="${POST}"; art=cap ;;
      pre_cap) proj="${PRE}"; art=cap ;;
      post_none) proj="${POST}"; art=none ;;
      *) printf '未知模式：%s\n' "${mode}" >&2; exit 2 ;;
    esac
    for tpl in ${D271_TPLS}; do
      mt="${D271_MAX_TURNS:-25}"
      if [ -z "${D271_MAX_TURNS:-}" ] && [ "${tpl}" = "A" ]; then
        mt=35
      fi
      run "${proj}" "d271_${mode}_${tpl}" "${D271}" \
        --templates="${tpl}" --floors="${D271_FLOORS}" --lines="${D271_LINES}" \
        --teams=1 --seeds="${SEEDS}" --artifact="${art}" --max-turns="${mt}"
    done
  done
fi

echo "[$(date '+%F %T')] ALL DONE"
