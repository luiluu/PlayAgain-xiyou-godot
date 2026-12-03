#!/bin/zsh
# T536：抗性矩阵量数（T527／T501 同口径：31～36 层，C 三阵容、A/B/D 各一阵容，种子 1～3，max-turns 25［A 35］，不带神器）
# 用法：run.sh <目录名> [额外参数…]，例：run.sh 基线；run.sh r1f0_e9 --relem=9 --rand=1 --fixed=0
# 只跑几层：FLOORS="31 32" run.sh …；35／36 层只跑一条线：LNS=war run.sh …；并发 P（默认 4，Kyo 机器 8 核，上限 4）
set -u
TAG=$1; shift
EXTRA="$*"
ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
OUT="$(cd "$(dirname "$0")" && pwd)/$TAG"
mkdir -p $OUT
jobs=()
FLOORS=(${=FLOORS:-31 32 33 34 35 36})
TPLS=(${=TPLS:-C A B D})
LNS=${LNS:-war,famine,death,plague}
for t in $TPLS; do for f in $FLOORS; do n=1; [ "$t" = C ] && n=3; jobs+=("$t $n $f"); done; done
printf '%s\n' "${jobs[@]}" | xargs -P ${P:-4} -L 1 zsh -c '
t=$0; n=$1; f=$2; mt=25; [ "$t" = A ] && mt=35
H=$(mktemp -d)
env HOME=$H '$ROOT'/03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy --path '$ROOT'/03_再刷重制_Godot/01_Godot工程 \
 -s res://tests/test_main_loop.gd res://tests/virtual_player/t536_resist_bench.tscn -- \
 --templates=$t --floors=$f --lines='$LNS' --teams=$n --seeds=1,2,3 --artifact=none --max-turns=$mt '"$EXTRA"' \
 --out='$OUT'/${t}_$f.json > '$OUT'/${t}_$f.log 2>&1
echo "DONE $t $f exit=$? $(grep -c SCRIPT\ ERROR '$OUT'/${t}_$f.log)"
rm -rf $H
'
echo ALL_DONE
