#!/usr/bin/env bash
# T678 返修 R2 量数复现：逐下记账自检＋同格扬名正样本（C 档 30／31 层，狂妄／无我 10 阶，种子 1～3）
# T725 改用 07_开发环境/量数公共.sh：
#   - 开跑前校验基线指纹、失效锁回收、整机 Godot 计数严格用 pgrep -x Godot（满 4 个就排队）
#   - 所有 Godot 带 --audio-driver Dummy 与每进程独立临时 HOME、任一步失败即非零退出，不再打印 ALL DONE
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
BENCH_LIB="${ROOT}/03_再刷重制_Godot/07_开发环境/量数公共.sh"
# shellcheck source=../../../../../03_再刷重制_Godot/07_开发环境/量数公共.sh
source "${BENCH_LIB}"

GODOT="${BENCH_GODOT:-${ROOT}/03_再刷重制_Godot/07_开发环境/godot}"
POST="${ROOT}/03_再刷重制_Godot/01_Godot工程"
OUT="${T678_OUT:-$(cd "$(dirname "$0")" && pwd)}"
mkdir -p "${OUT}"

SLOT="res://tests/virtual_player/t678_growth_artifact_bench.tscn"
D271="res://tests/virtual_player/t438_d271_benchmark.tscn"

# 开跑前校验改后基线指纹
POST_REV="${POST_REV:-HEAD}"
FP_FILES=(
  modes/xiyou/tianqi_data/gear_table.json
  modes/xiyou/core/tianqi_gear.gd
  modes/xiyou/core/heartsteel.gd
  modes/xiyou/core/hubris.gd
  modes/xiyou/core/demon_crown.gd
)
bench_fp_check "${ROOT}" "${POST}" "${POST_REV}" "${FP_FILES[@]}"

run_scene() {  # run_scene <名> <场景> <参数…>
  local name="$1" scene="$2"
  shift 2
  bench_run_godot \
    --godot "${GODOT}" \
    --proj "${POST}" \
    --name "${name}" \
    --scene "${scene}" \
    --log "${OUT}/${name}.log" \
    --out "${OUT}/${name}.json" \
    -- "$@"
}

SEEDS="${SEEDS:-1,2,3}"
if [ "${SKIP_DONE:-0}" != "1" ]; then
  run_scene selftest_C30 "${SLOT}" --mode=selftest --slot-tpl=C --slot-floor=30
  for fl in ${SLOT_FLOORS:-30 31}; do
    run_scene "slot_C${fl}_dps" "${SLOT}" \
      --mode=slot --slot-tpl=C --slot-floor="${fl}" --slot-line=war --side=dps \
      --keys=hubris_10,ataraxia_10 --seeds="${SEEDS}" --max-turns="${SLOT_MAX_TURNS:-50}"
  done
fi

# 扬名正样本：32 层（扬名会在中途触发），白色恶魔 108 戴狂妄／无我 10 阶
if [ "${SKIP_SLOT:-0}" != "1" ]; then
  run_scene slot_C32_dps108 "${SLOT}" \
    --mode=slot --slot-tpl=C --slot-floor=32 --slot-line=war --side=dps \
    --keys=hubris_10,ataraxia_10 --seeds="${SEEDS}" --max-turns="${SLOT32_MAX_TURNS:-40}" --dps-actor=108
fi

# D271 改后组重跑（默认 C、D）
if [ "${SKIP_D271:-0}" != "1" ]; then
  for tpl in ${D271_TPLS:-C D}; do
    mt="${D271_MAX_TURNS:-25}"
    if [ -z "${D271_MAX_TURNS:-}" ] && [ "${tpl}" = "A" ]; then
      mt=35
    fi
    run_scene "d271_post_cap_${tpl}" "${D271}" \
      --templates="${tpl}" --floors="${D271_FLOORS:-31-36}" --lines="${D271_LINES:-war,famine,death,plague}" \
      --teams=1 --seeds="${SEEDS}" --artifact=cap --max-turns="${mt}"
  done
fi

echo "[$(date '+%F %T')] ALL DONE"
