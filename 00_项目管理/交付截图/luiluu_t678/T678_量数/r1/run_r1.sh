#!/usr/bin/env bash
# T678 返修 R1 量数一键复现（所有 Godot 带 --audio-driver Dummy、临时 HOME、测试模式由脚手架护栏关；整机 Godot 满 4 个就排队，一次只起 1 个）
# 用法：run_r1.sh <改前工程目录（4f06781e0 的 01_Godot工程，即 T526 夹阶：心之钢 5 阶／狂妄 1 阶／头顶 30%）>
set -euo pipefail  # R2 P3-3：任一步失败即退出（原来 -uo 不带 -e，且 exit=$? 读的是 date 的退出码）
ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
GODOT="$ROOT/03_再刷重制_Godot/07_开发环境/godot"
POST="$ROOT/03_再刷重制_Godot/01_Godot工程"
PRE="${1:?改前工程目录}"
OUT="$(cd "$(dirname "$0")" && pwd)"
export HOME="${T678_HOME:-$(mktemp -d)}"
D271="res://tests/virtual_player/t438_d271_benchmark.tscn"
SLOT="res://tests/virtual_player/t678_growth_artifact_bench.tscn"

# R2 P3-3：开跑前校验改前基线指纹——改前工程里这几份文件要和 4f06781e0（含 T526 夹阶：心之钢 5 阶／狂妄 1 阶／头顶 30%）逐字节一致，
# 改后工程要和当前 HEAD 一致（工作区有未提交改动也算不一致）。不一致直接退出，不跑。
BASE_REV=4f06781e0
FP_FILES=(modes/xiyou/tianqi_data/gear_table.json modes/xiyou/core/tianqi_gear.gd modes/xiyou/core/heartsteel.gd modes/xiyou/core/hubris.gd modes/xiyou/core/demon_crown.gd)
fp_check() {  # fp_check <工程目录> <提交>
  local proj="$1" rev="$2" f want got
  for f in "${FP_FILES[@]}"; do
    want="$(git -C "$ROOT" show "$rev:03_再刷重制_Godot/01_Godot工程/$f" | shasum -a 256 | cut -d' ' -f1)"
    got="$(shasum -a 256 < "$proj/$f" | cut -d' ' -f1)"
    if [ "$want" != "$got" ]; then echo "基线指纹不符：$proj/$f ≠ $rev" >&2; exit 3; fi
  done
  echo "指纹通过：$proj = $rev（${#FP_FILES[@]} 份）"
}
fp_check "$PRE" "$BASE_REV"
fp_check "$POST" HEAD
[ -x "$GODOT" ] || { echo "找不到 Godot：$GODOT" >&2; exit 3; }

wait_slot() { while [ "$(pgrep -x Godot | wc -l)" -ge 4 ]; do sleep 20; done; }
run() {  # run <工程> <名> <场景> <参数…>
  local proj="$1" name="$2" scene="$3"; shift 3
  wait_slot
  echo "[$(date '+%F %T')] start $name"
  local rc=0
  "$GODOT" --headless --audio-driver Dummy --path "$proj" -s res://tests/test_main_loop.gd "$scene" -- "$@" --out="$OUT/$name.json" > "$OUT/$name.log" 2>&1 || rc=$?
  echo "[$(date '+%F %T')] end $name exit=$rc"
  if [ "$rc" -ne 0 ]; then echo "失败：$name 退出码 $rc，见 $OUT/$name.log" >&2; exit "$rc"; fi
  [ -s "$OUT/$name.json" ] || { echo "失败：$name 没写出 $OUT/$name.json" >&2; exit 4; }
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
