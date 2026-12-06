#!/usr/bin/env bash
# T678 返修 R1 量数一键复现（所有 Godot 带 --audio-driver Dummy、临时 HOME、测试模式由脚手架护栏关；整机 Godot 满 4 个就排队，一次只起 1 个）
# 用法：run_r1.sh <改前工程目录（4f06781e0 的 01_Godot工程，即 T526 夹阶：心之钢 5 阶／狂妄 1 阶／头顶 30%）>
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
GODOT="$ROOT/03_再刷重制_Godot/07_开发环境/godot"
POST="$ROOT/03_再刷重制_Godot/01_Godot工程"
PRE="${1:?改前工程目录}"
OUT="$(cd "$(dirname "$0")" && pwd)"
export HOME="${T678_HOME:-$(mktemp -d)}"
D271="res://tests/virtual_player/t438_d271_benchmark.tscn"
SLOT="res://tests/virtual_player/t678_growth_artifact_bench.tscn"

wait_slot() { while [ "$(pgrep -x Godot | wc -l)" -ge 4 ]; do sleep 20; done; }
run() {  # run <工程> <名> <场景> <参数…>
  local proj="$1" name="$2" scene="$3"; shift 3
  wait_slot
  echo "[$(date '+%F %T')] start $name"
  "$GODOT" --headless --audio-driver Dummy --path "$proj" -s res://tests/test_main_loop.gd "$scene" -- "$@" --out="$OUT/$name.json" > "$OUT/$name.log" 2>&1
  echo "[$(date '+%F %T')] end $name exit=$?"
}

# 1. P2-2 扬名实打权重（逐下记账）：C 档同格，30 层与 31 层，空栏／狂妄 10 阶／无我 10 阶，种子 1～3
for fl in 30 31; do
  run "$POST" "slot_C${fl}_dps" "$SLOT" --mode=slot --slot-tpl=C --slot-floor=$fl --slot-line=war --side=dps --keys=hubris_10,ataraxia_10 --seeds=1,2,3 --max-turns=50
done

# 2. P2-1 D271 五档基准队（模板 A～D 各取第 1 支合法阵容）31～36 层，35／36 层四线全跑，种子 1～3；改后 cap、改前 cap（T526 夹阶）、空栏 none
for mode in post_cap pre_cap; do  # R1 实跑这两组；空栏 post_none 组 A 档太慢砍掉（要补时加回 post_none）
  case $mode in
    post_cap) proj="$POST"; art=cap;;
    pre_cap) proj="$PRE"; art=cap;;
    post_none) proj="$POST"; art=none;;
  esac
  for tpl in A B C D; do
    mt=25; [ "$tpl" = "A" ] && mt=35
    run "$proj" "d271_${mode}_${tpl}" "$D271" --templates=$tpl --floors=31-36 --lines=war,famine,death,plague --teams=1 --seeds=1,2,3 --artifact=$art --max-turns=$mt
  done
done
echo "[$(date '+%F %T')] ALL DONE"
