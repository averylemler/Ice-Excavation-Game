#!/bin/sh
# Runs the automated tests, one Godot per test file and several at the same time.
#   GODOT=/path/to/godot tools/run_tests.sh [filter, default all] [how many at once, default 1 per processor core]
# Every test file gets its own empty save folder, so they can't disturb each
# other. The timing tests (tests/perf) run last, one at a time: a busy
# computer would make them fail. Exit code 0 = all passed.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
FILTER="${1:-}"
JOBS="${2:-$(getconf _NPROCESSORS_ONLN 2> /dev/null || echo 4)}"
LIMIT="${LIMIT:-900}" # seconds one test file may take
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
export GODOT OUT LIMIT

cat > "$OUT/one.sh" << 'EOF'
#!/bin/sh
# $1 = test file
name="$(echo "$1" | tr '/' '_')"
mkdir -p "$OUT/$name"
# Linux and macOS / Windows (Git Bash) places for user:// folders.
XDG_DATA_HOME="$OUT/$name" APPDATA="$OUT/$name" timeout "$LIMIT" "$GODOT" --headless --path . \
	-s res://tests/run_tests.gd -- "$1" > "$OUT/$name.log" 2>&1
code=$?
[ "$code" -lt 2 ] || echo "  FAIL  $1 :: stopped early or took over $LIMIT s (exit code $code)" >> "$OUT/$name.log"
grep -E "^  (PASS|FAIL)|^        - " "$OUT/$name.log"
[ "$code" -eq 0 ] || grep -E -A3 "SCRIPT ERROR" "$OUT/$name.log" | head -40
exit 0
EOF

# Files with the most tests first, so no long one is left for the end.
files() {
	find tests -name 'test_*.gd' ! -name test_case.gd | grep -F -- "$FILTER" | grep "$@" '^tests/perf/' \
		| while read -r f; do echo "$(grep -c '^func test_' "$f") $f"; done | sort -rn | cut -d' ' -f2
}
START="$(date +%s)"
files -v | xargs -r -P "$JOBS" -n 1 sh "$OUT/one.sh"
files -e | xargs -r -P 1 -n 1 sh "$OUT/one.sh"
PASSED="$(cat "$OUT"/*.log 2> /dev/null | grep -c '^  PASS')"
FAILED="$(cat "$OUT"/*.log 2> /dev/null | grep -c '^  FAIL')"
echo
echo "$PASSED passed, $FAILED failed in $(($(date +%s) - START)) s"
[ "$FAILED" -eq 0 ] && [ "$PASSED" -gt 0 ]
