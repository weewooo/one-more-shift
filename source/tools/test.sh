#!/usr/bin/env bash
# Linux/cloud twin of tools/test.ps1: unit tests, then every tests/smoke_*.tscn headless. Exit 0 = all pass.
# GODOT env var = path to a Godot 4.8 linux binary. Options: --skip-smoke, --skip-import, --only <smoke_name>, -j N (parallel smokes).
# Fails on non-zero exit, on SCRIPT ERROR / Parse Error / Failed to load script / Compile Error lines, or a missing PASSED marker.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
SKIP_SMOKE=0; SKIP_IMPORT=0; ONLY=""; JOBS=1
while [ $# -gt 0 ]; do
	case "$1" in
		--skip-smoke) SKIP_SMOKE=1 ;;
		--skip-import) SKIP_IMPORT=1 ;;
		--only) ONLY="$2"; shift ;;
		-j) JOBS="$2"; shift ;;
	esac
	shift
done
LOG="${TMPDIR:-/tmp}/fps_test_logs"; mkdir -p "$LOG"
BAD='SCRIPT ERROR|Parse Error|Failed to load script|Compile Error'

if [ $SKIP_IMPORT -eq 0 ]; then
	"$GODOT" --headless --path "$ROOT" --import > "$LOG/import.log" 2>&1
	c=$?
	if [ $c -ne 0 ] || grep -qE "^ERROR:.*(Failed loading resource)|$BAD" "$LOG/import.log"; then
		tail -40 "$LOG/import.log"; echo "IMPORT FAILED (exit $c)"; exit 1
	fi
fi

if [ -z "$ONLY" ]; then
	"$GODOT" --headless --path "$ROOT" -s res://tests/run_tests.gd > "$LOG/unit.log" 2>&1
	c=$?
	grep -E "FAIL|PASSED|$BAD" "$LOG/unit.log"
	if [ $c -ne 0 ] || grep -qE "$BAD" "$LOG/unit.log"; then echo "UNIT TESTS FAILED (exit $c)"; exit 1; fi
fi
[ $SKIP_SMOKE -eq 1 ] && exit 0

run_smoke() {
	local name="$1" log="$LOG/$1.log"
	"$GODOT" --headless --path "$ROOT" "res://tests/$name.tscn" --quit-after 40000 > "$log" 2>&1
	local c=$?
	if [ $c -eq 0 ] && grep -qE "$BAD" "$log"; then c=1; fi
	if [ $c -eq 0 ] && ! grep -q PASSED "$log"; then c=2; fi
	if [ $c -eq 0 ] && [ "$name" = smoke_weapon ]; then
		n=$(grep -oE 'sfx plays [0-9]+' "$log" | head -1 | grep -oE '[0-9]+$')
		[ -z "$n" ] || [ "$n" -eq 0 ] && c=3
	fi
	if [ $c -eq 0 ]; then echo "ok   $name"; else echo "FAIL $name (code $c, log $log)"; fi
	return $c
}
export -f run_smoke; export GODOT ROOT LOG BAD

if [ -n "$ONLY" ]; then names="$ONLY"; else names=$(cd "$ROOT/tests" && ls smoke_*.tscn | sed 's/\.tscn$//'); fi
out=$(printf '%s\n' $names | xargs -P "$JOBS" -I{} bash -c 'run_smoke {}')
echo "$out"
if echo "$out" | grep -q '^FAIL'; then echo "SMOKE FAILED"; exit 1; fi
echo "ALL TESTS + SMOKE PASSED"
