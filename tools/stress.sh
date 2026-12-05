#!/usr/bin/env bash
# Sandbox stress tests: random circuits through the model and the real UI.
# Fails if Godot reports any script error.  Usage: GODOT=/path/to/godot tools/stress.sh [rounds]
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
out=$(mktemp)
"$G" --headless --path . --script res://tests/fuzz.gd >"$out" 2>&1
xvfb-run -a -s "-screen 0 1400x800x24" "$G" --path . --resolution 1280x720 res://tools/UiFuzz.tscn -- rounds="${1:-4}" >>"$out" 2>&1
grep -E "fuzz:|UIFUZZ" "$out"
if grep -q "SCRIPT ERROR" "$out"; then
	grep -A2 "SCRIPT ERROR" "$out" | sort | uniq -c | sort -rn | head -20
	echo "STRESS FAILED"; exit 1
fi
tools/levelgen/check.sh || { echo "STRESS FAILED"; exit 1; }
echo "STRESS OK: no script errors"
