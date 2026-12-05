#!/bin/zsh
# T692 段 1：35/36 层四线各自最对口系四态实打（death=8神圣, war=2火焰, famine=3寒冰, plague=6自然）
set -u
D="$(cd "$(dirname "$0")" && pwd)"
for pair in "death:8" "war:2" "famine:3" "plague:6"; do
  ln="${pair%%:*}"
  el="${pair##*:}"
  for st in "r0f0:0:0" "r1f0:1:0" "r0f1:0:1" "r1f1:1:1"; do
    tag="${st%%:*}"
    rest="${st#*:}"
    rn="${rest%%:*}"
    fx="${rest##*:}"
    echo "=== START ${tag}_${ln}_e${el} ==="
    FLOORS="35 36" LNS="$ln" P="${P:-3}" "$D/run.sh" "${tag}_${ln}_e${el}" --relem="$el" --rand="$rn" --fixed="$fx"
  done
done
echo "ALL_35_36_DONE"
