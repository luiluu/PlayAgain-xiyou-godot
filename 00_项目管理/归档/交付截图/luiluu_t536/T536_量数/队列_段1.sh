#!/bin/zsh
# T536 续做段 1：补 35／36 层基线（骑士式伤害记账后）＋31 层雷 5 的另外三态；并发 4
cd "$(dirname "$0")"
FLOORS="35 36" ./run.sh 基线
for rf in "1 0" "0 1" "1 1"; do r=${rf% *}; f=${rf#* }; FLOORS="31" ./run.sh r${r}f${f}_e5 --relem=5 --rand=$r --fixed=$f; done
echo QUEUE_DONE
