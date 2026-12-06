#!/bin/bash
# Runs every scenario in this folder on a chip (default: pocket_v10) and prints PASS/FAIL per scenario.
# usage: run_all.sh [chip.txt] [glob-prefix]   e.g. run_all.sh chips/cathedral/pocket_v9.txt b_
# Uses the repo's sfsim (it simulates the mesh triangle budget). --no-story: automation, no writer's-sim story.
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
CHIP="${1:-$ROOT/chips/cathedral/pocket_v10.txt}"
PFX="${2:-}"
SF="$ROOT/sfsim-iterate/scripts"
pass=0; fail=0
for s in "$HERE"/${PFX}*.json; do
  n="$(basename "$s" .json)"
  case "$n" in cpu_*) continue;; esac
  out="$(python3 "$SF/sfsim.py" run "$CHIP" -s "$s" --no-frames --no-story 2>&1)"
  if echo "$out" | grep -q "^RESULT: PASS"; then echo "PASS $n"; pass=$((pass+1))
  else echo "FAIL $n"; echo "$out" | grep -E "^RESULT|^EXPECT|^ERROR" | head -5 | sed 's/^/     /'; fail=$((fail+1)); fi
done
echo "TOTAL pass=$pass fail=$fail"
[ "$fail" = 0 ]
