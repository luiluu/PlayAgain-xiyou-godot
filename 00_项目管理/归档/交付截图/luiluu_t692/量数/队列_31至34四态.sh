#!/bin/zsh
# T692 段 2：31 层雷(5) 与 32～34 层黑暗(9) 四态复量（与 T536 同口径）
set -u
D="$(cd "$(dirname "$0")" && pwd)"
for st in "r0f0:0:0" "r1f0:1:0" "r0f1:0:1" "r1f1:1:1"; do
  tag="${st%%:*}"
  rest="${st#*:}"
  rn="${rest%%:*}"
  fx="${rest##*:}"
  echo "=== START ${tag}_e5 (F31) ==="
  FLOORS="31" P="${P:-1}" "$D/run.sh" "${tag}_e5" --relem=5 --rand="$rn" --fixed="$fx"
done
for st in "r0f0:0:0" "r1f0:1:0" "r0f1:0:1" "r1f1:1:1"; do
  tag="${st%%:*}"
  rest="${st#*:}"
  rn="${rest%%:*}"
  fx="${rest##*:}"
  echo "=== START ${tag}_e9 (F32-34) ==="
  FLOORS="32 33 34" P="${P:-1}" "$D/run.sh" "${tag}_e9" --relem=9 --rand="$rn" --fixed="$fx"
done
echo "ALL_31_34_DONE"
