#!/bin/zsh
# T692：抗性矩阵与 35/36 层重标量数（与 T536／T527／T501 同口径：D271 五档基准队，C 三阵容、A/B/D 各一阵容，种子 1～3，max-turns 25［A 35］，不带神器）
# 每进程独立临时 HOME、--audio-driver Dummy、T689 护栏、默认并发 1（最大 2；带原子锁在启动 Godot 前用 ps 守卫整机真实 Godot 进程不超 4 个）。
set -u
TAG=$1; shift
EXTRA="$*"
ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
OUT="$(cd "$(dirname "$0")" && pwd)/$TAG"
mkdir -p "$OUT"
jobs=()
FLOORS=(${=FLOORS:-31 32 33 34 35 36})
TPLS=(${=TPLS:-C A B D})
LNS=${LNS:-war,famine,death,plague}
P_LIM=${P:-1}
[ "$P_LIM" -gt 2 ] && P_LIM=2
for t in $TPLS; do for f in $FLOORS; do n=1; [ "$t" = C ] && n=3; jobs+=("$t $n $f"); done; done
printf '%s\n' "${jobs[@]}" | xargs -P "$P_LIM" -L 1 zsh -c '
t=$0; n=$1; f=$2; mt=25; [ "$t" = A ] && mt=35
LOCKDIR="/tmp/t692_godot_spawn.lock"
while ! mkdir "$LOCKDIR" 2>/dev/null; do sleep 1; done
held=1
trap '\''[ "${held:-0}" = 1 ] && rmdir "$LOCKDIR" 2>/dev/null || true'\'' EXIT INT TERM
while true; do
  gcnt=$(ps -eo pid,comm,args | grep -E "MacOS/Godot" | grep -v grep | wc -l | tr -d " ")
  [ "$gcnt" -le 3 ] && break
  sleep 5
done
H=$(mktemp -d)
env HOME=$H "'"$ROOT"'/03_再刷重制_Godot/07_开发环境/godot" --headless --audio-driver Dummy --path "'"$ROOT"'/03_再刷重制_Godot/01_Godot工程" \
 -s res://tests/test_main_loop.gd res://tests/virtual_player/t536_resist_bench.tscn -- \
 --templates=$t --floors=$f --lines="'"$LNS"'" --teams=$n --seeds=1,2,3 --artifact=none --max-turns=$mt '"$EXTRA"' \
 --out="'"$OUT"'/${t}_$f.json" > "'"$OUT"'/${t}_$f.log" 2>&1 &
gpid=$!
sleep 2
rmdir "$LOCKDIR" 2>/dev/null || true
held=0
wait "$gpid"
rc=$?
err=$(grep -c "SCRIPT ERROR" "'"$OUT"'/${t}_$f.log" || true)
vp=$(grep -c "VP_TEST_MODE|.*isolated=false" "'"$OUT"'/${t}_$f.log" || true)
echo "DONE $t $f exit=$rc err=$err vp=$vp"
rm -rf "$H"
'
echo ALL_DONE
