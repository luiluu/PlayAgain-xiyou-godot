#!/usr/bin/env bash
# T678 返修 R2 量数复现：逐下记账自检＋同格扬名正样本（C 档 30／31 层，狂妄／无我 10 阶，种子 1～3）
# 所有 Godot 带 --audio-driver Dummy、临时 HOME、测试模式由脚手架护栏关；整机 Godot 满 4 个就排队，一次只起 1 个；任一步失败即退出
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
GODOT="$ROOT/03_再刷重制_Godot/07_开发环境/godot"
POST="$ROOT/03_再刷重制_Godot/01_Godot工程"
OUT="$(cd "$(dirname "$0")" && pwd)"
export HOME="${T678_HOME:-$(mktemp -d)}"
SLOT="res://tests/virtual_player/t678_growth_artifact_bench.tscn"
[ -x "$GODOT" ] || { echo "找不到 Godot：$GODOT" >&2; exit 3; }
wait_slot() { while [ "$(pgrep -x Godot | wc -l)" -ge 4 ]; do sleep 20; done; }
run() {  # run <名> <参数…>
  local name="$1"; shift
  wait_slot
  echo "[$(date '+%F %T')] start $name"
  local rc=0
  "$GODOT" --headless --audio-driver Dummy --path "$POST" -s res://tests/test_main_loop.gd "$SLOT" -- "$@" --out="$OUT/$name.json" > "$OUT/$name.log" 2>&1 || rc=$?
  echo "[$(date '+%F %T')] end $name exit=$rc"
  if [ "$rc" -ne 0 ]; then echo "失败：$name 退出码 $rc" >&2; exit "$rc"; fi
  [ -s "$OUT/$name.json" ] || { echo "失败：$name 没写出 json" >&2; exit 4; }
}
if [ "${SKIP_DONE:-0}" != 1 ]; then
  run selftest_C30 --mode=selftest --slot-tpl=C --slot-floor=30
  for fl in 30 31; do
    run "slot_C${fl}_dps" --mode=slot --slot-tpl=C --slot-floor=$fl --slot-line=war --side=dps --keys=hubris_10,ataraxia_10 --seeds=1,2,3 --max-turns=50
  done
fi
# 扬名正样本：32 层（扬名会在中途触发），白色恶魔 108 戴狂妄／无我 10 阶（30／31 层单体首领只在最后一击给扬名，三爷扬名下 0 下）
[ "${SKIP_SLOT:-0}" = 1 ] || run slot_C32_dps108 --mode=slot --slot-tpl=C --slot-floor=32 --slot-line=war --side=dps --keys=hubris_10,ataraxia_10 --seeds=1,2,3 --max-turns=40 --dps-actor=108
# D271 改后组重跑（R2 修了 hubris.gd 扬名被公式预估影子清掉，D271 输出位戴无我，改后数会变；改前组不重跑，沿用 R1）
D271="res://tests/virtual_player/t438_d271_benchmark.tscn"
for tpl in ${D271_TPLS:-C D}; do  # R2 只重跑戴无我的 C、D（A、B 不戴狂妄／无我，影子修复碰不到）
  mt=25; [ "$tpl" = "A" ] && mt=35
  wait_slot; echo "[$(date '+%F %T')] start d271_post_cap_$tpl"; rc=0
  "$GODOT" --headless --audio-driver Dummy --path "$POST" -s res://tests/test_main_loop.gd "$D271" -- --templates=$tpl --floors=31-36 --lines=war,famine,death,plague --teams=1 --seeds=1,2,3 --artifact=cap --max-turns=$mt --out="$OUT/d271_post_cap_$tpl.json" > "$OUT/d271_post_cap_$tpl.log" 2>&1 || rc=$?
  echo "[$(date '+%F %T')] end d271_post_cap_$tpl exit=$rc"; [ "$rc" -eq 0 ] || exit "$rc"; [ -s "$OUT/d271_post_cap_$tpl.json" ] || exit 4
done
echo "[$(date '+%F %T')] ALL DONE"
