#!/bin/zsh
# T536 续做段 2：32～34 层黑暗 9 四态；并发 4
cd "$(dirname "$0")"
for rf in "0 0" "1 0" "0 1" "1 1"; do r=${rf% *}; f=${rf#* }; FLOORS="32 33 34" ./run.sh r${r}f${f}_e9 --relem=9 --rand=$r --fixed=$f; done
echo QUEUE_DONE
