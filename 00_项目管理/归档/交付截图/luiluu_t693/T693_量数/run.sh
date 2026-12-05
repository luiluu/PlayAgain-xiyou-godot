#!/bin/zsh
# T693 R1（P2-1）：在 T689 测试模式护栏（ensure_off）下复量 31 层雷(5) 与 34 层黑暗(9)
# 口径：D271 五档基准队（C×3、A/B/D×1，种子 1～3，max-turns 25［A 35］，不带神器，四态 r0f0/r1f0/r0f1/r1f1，临时 HOME）
# 并发节流：用互斥锁检查全机 Godot 进程数严格 < 4 才拉起，绝不与并行车道（如 T692）合计超 4
set -u
ROOT="$(cd "$(dirname "$0")/../../../../.." && pwd)"
OUT="$(cd "$(dirname "$0")" && pwd)"
LOCK="/tmp/t693_r1_godot_gate.lock"
rm -rf "$LOCK"
mkdir -p "$OUT"

jobs=()
for spec in "31 5" "34 9"; do
  f=${spec% *}; relem=${spec#* }
  for rf in "0 0" "1 0" "0 1" "1 1"; do
    r=${rf% *}; fx=${rf#* }
    tag="r${r}f${fx}_e${relem}"
    mkdir -p "$OUT/$tag"
    for t in C A B D; do
      n=1; [ "$t" = C ] && n=3
      jobs+=("$tag $t $n $f $relem $r $fx")
    done
  done
done

export ROOT OUT
printf '%s\n' "${jobs[@]}" | xargs -P 4 -L 1 zsh -c '
tag=$0; t=$1; n=$2; f=$3; relem=$4; r=$5; fx=$6
mt=25; [ "$t" = A ] && mt=35
OUT_DIR="$OUT/$tag"
LOCK="/tmp/t693_r1_godot_gate.lock"
H=$(mktemp -d)
# 临界区内确认全机 Godot < 4 再启动，避免并发穿透
while true; do
  if mkdir "$LOCK" 2>/dev/null; then
    cnt=$(ps -eo args | grep -c "[C]ontents/MacOS/Godot" || true)
    if [ "$cnt" -lt 4 ]; then
      env HOME="$H" "$ROOT/03_再刷重制_Godot/07_开发环境/godot" --headless --audio-driver Dummy --path "$ROOT/03_再刷重制_Godot/01_Godot工程" \
        -s res://tests/test_main_loop.gd res://tests/virtual_player/t536_resist_bench.tscn -- \
        --templates=$t --floors=$f --lines=war,famine,death,plague --teams=$n --seeds=1,2,3 --artifact=none --max-turns=$mt \
        --relem=$relem --rand=$r --fixed=$fx \
        --out="$OUT_DIR/${t}_${f}.json" > "$OUT_DIR/${t}_${f}.log" 2>&1 &
      gpid=$!
      python3 -c "import time; time.sleep(1.5)"
      rmdir "$LOCK" 2>/dev/null || true
      break
    fi
    rmdir "$LOCK" 2>/dev/null || true
  fi
  python3 -c "import time; time.sleep(5)"
done
wait $gpid
rc=$?
err=$(grep -c "SCRIPT ERROR" "$OUT_DIR/${t}_${f}.log" || true)
iso=$(grep "VP_TEST_MODE|" "$OUT_DIR/${t}_${f}.log" | head -1)
echo "DONE $tag $t $f exit=$rc err=$err $iso"
rm -rf "$H"
'

rm -rf "$LOCK"

echo "=== VP_TEST_MODE CHECK ==="
grep -h "VP_TEST_MODE|" "$OUT"/*/*.log | sort | uniq -c

echo "=== SUMMARY 31 THUNDER ==="
python3 "$ROOT/00_项目管理/归档/交付截图/luiluu_t536/T536_量数/抗性矩阵汇总.py" 实打 5 \
  "$OUT/r0f0_e5" "$OUT/r1f0_e5" "$OUT/r0f1_e5" "$OUT/r1f1_e5" > "$OUT/实打_31雷.md"
python3 "$ROOT/00_项目管理/归档/交付截图/luiluu_t536/T536_量数/逐种子.py" 5 \
  "$OUT/r0f0_e5" "$OUT/r1f0_e5" "$OUT/r0f1_e5" "$OUT/r1f1_e5" > "$OUT/逐种子_31雷.md"

echo "=== SUMMARY 34 DARK ==="
python3 "$ROOT/00_项目管理/归档/交付截图/luiluu_t536/T536_量数/抗性矩阵汇总.py" 实打 9 \
  "$OUT/r0f0_e9" "$OUT/r1f0_e9" "$OUT/r0f1_e9" "$OUT/r1f1_e9" > "$OUT/实打_34黑暗.md"
python3 "$ROOT/00_项目管理/归档/交付截图/luiluu_t536/T536_量数/逐种子.py" 9 \
  "$OUT/r0f0_e9" "$OUT/r1f0_e9" "$OUT/r0f1_e9" "$OUT/r1f1_e9" > "$OUT/逐种子_34黑暗.md"

echo "BENCH_R1_ALL_DONE"
