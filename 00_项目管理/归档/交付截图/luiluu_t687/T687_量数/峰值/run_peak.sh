#!/bin/zsh
# T687：全角色峰值（T527 炼狱探针口径），CAP_NINE 0／1 × 种子 × 4 片；用法：run_peak.sh "<种子列表>" [并发]
set -u
O="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$O/../../../../../.." && pwd)/03_再刷重制_Godot"
SEEDS=(${=1})
P=${2:-2}
jobs=()
for s in $SEEDS; do for c in 0 1; do for k in 1 2 3 4; do jobs+=("$s $c $k"); done; done; done
printf '%s\n' "${jobs[@]}" | xargs -P $P -L 1 zsh -c '
s=$0; c=$1; k=$2; A=$(sed -n "${k}p" '$O'/actors.txt); f='$O'/cap${c}_s${s}_p${k}
[ -s $f.json ] && { echo "SKIP $f"; exit 0; }
env HOME=$(mktemp -d) '$ROOT'/07_开发环境/godot --headless --audio-driver Dummy --path '$ROOT'/01_Godot工程 -s res://tests/test_main_loop.gd res://tests/virtual_player/t687_peak_probe.tscn -- --tier=all --actors=$A --book-build=lianyu --noisy --seed=$s --cap-nine=$c --force-all-tiers --out=$f.json > $f.log 2>&1
echo "exit $?" >> $f.log; echo "DONE $f $(tail -1 $f.log) err=$(grep -c "SCRIPT ERROR" $f.log)"
'
echo ALL_DONE
