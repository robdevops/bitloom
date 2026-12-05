#!/usr/bin/env bash
# Sandbox stress tests: random circuits through the model and the real UI.
# Fails if Godot reports any script error, exits badly, or a stage never
# finished.  Usage: GODOT=/path/to/godot tools/stress.sh [rounds]
set -u
G="${GODOT:-godot}"
cd "$(dirname "$0")/.."
out=$(mktemp)
trap 'rm -f "$out"' EXIT
bad=0
"$G" --headless --path . --script res://tests/fuzz.gd >"$out" 2>&1 || { echo "model fuzz: Godot exited with status $?"; bad=1; }
xvfb-run -a -s "-screen 0 1400x800x24" "$G" --path . --resolution 1280x720 res://tools/UiFuzz.tscn -- rounds="${1:-4}" >>"$out" 2>&1 || { echo "UI fuzz: Godot exited with status $?"; bad=1; }
grep -E "fuzz:|UIFUZZ" "$out"
if grep -q "SCRIPT ERROR" "$out"; then
	grep -A2 "SCRIPT ERROR" "$out" | sort | uniq -c | sort -rn | head -20
	bad=1
fi
if grep -E "Cannot open level|Bad level JSON" "$out" | sort | uniq -c | head -20 | grep .; then
	bad=1
fi
# a stage that never printed its last line did not really run
grep -q "fuzz: [0-9]* random circuits evaluated" "$out" || { echo "model fuzz did not finish"; bad=1; }
grep -q "UIFUZZ played [0-9]* random boards" "$out" || { echo "UI fuzz did not finish"; bad=1; }
if [ $bad -ne 0 ]; then
	tail -5 "$out"
	echo "STRESS FAILED"; exit 1
fi
tools/levelgen/check.sh || { echo "STRESS FAILED"; exit 1; }
echo "STRESS OK: no script errors"
