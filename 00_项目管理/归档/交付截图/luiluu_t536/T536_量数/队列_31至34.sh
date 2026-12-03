#!/bin/zsh
# T536 第一批：先补基线 35／36 层，再跑 31～34 层四态（31 层雷 5；32～34 层黑暗 9）；并发 4
cd "$(dirname "$0")"
FLOORS="35 36" ./run.sh 基线
for rf in "0 0" "1 0" "0 1" "1 1"; do
  r=${rf% *}; f=${rf#* }
  FLOORS="31" ./run.sh r${r}f${f}_e5 --relem=5 --rand=$r --fixed=$f
  FLOORS="32 33 34" ./run.sh r${r}f${f}_e9 --relem=9 --rand=$r --fixed=$f
done
echo QUEUE_DONE
