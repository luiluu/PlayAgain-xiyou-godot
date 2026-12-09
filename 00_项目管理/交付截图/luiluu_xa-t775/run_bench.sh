#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT_DIR="$ROOT/00_项目管理/交付截图/luiluu_xa-t775"
GODOT="$ROOT/03_再刷重制_Godot/07_开发环境/godot"
PROJ="$ROOT/03_再刷重制_Godot/01_Godot工程"

cnt="$(ps -axo comm | grep -c 'MacOS/Godot' || true)"
if [ "$cnt" -ge 6 ]; then
  echo "Godot count=$cnt >= 6, please wait and retry." >&2
  exit 1
fi

"$GODOT" --headless --audio-driver Dummy --path "$PROJ" \
  res://tests/virtual_player/t775_bench.tscn \
  -- --out "$OUT_DIR/t775_bench_result.json" \
  | tee "$OUT_DIR/t775_bench.log"
