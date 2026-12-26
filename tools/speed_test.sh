#!/bin/sh
# Runs the speed test on this version and adds it to docs/speed (history.json
# and index.html). Close other programs first: a busy computer looks like a
# slow game.
#   GODOT=/path/to/godot tools/speed_test.sh "What changed" [repeats, default 2]
# With a graphics card it opens a window and measures drawing too. Without one
# (cloud computers) it measures the game's work without a window, then counts
# triangles and draw calls with a software renderer (slow, needs xvfb-run).
set -eu
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
LABEL="${1:-}"
REPEATS="${2:-2}"
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
VERSION="$(git rev-parse --short HEAD)"
[ -z "$(git status --porcelain -- . ':!docs')" ] || VERSION="$VERSION+edits"
# Set VK_ICD_FILENAMES here if the software Vulkan driver isn't found by itself.
[ ! -f /opt/lavapipe/lvp_icd.json ] || export VK_ICD_FILENAMES="${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}"
HEADLESS="--headless"
[ ! -e /dev/dri ] && [ "$(uname)" = "Linux" ] || HEADLESS=""
i=1
while [ "$i" -le "$REPEATS" ]; do
	echo "Run $i of $REPEATS..."
	"$GODOT" $HEADLESS --path . -s res://tools/speed_test.gd -- out="$OUT/$i.json" version="$VERSION" > "$OUT/log.txt" 2>&1 \
		|| { tail -30 "$OUT/log.txt"; exit 1; }
	i=$((i + 1))
done
if [ -n "$HEADLESS" ] && command -v xvfb-run > /dev/null; then
	echo "Counting what is drawn..."
	xvfb-run -a -s "-screen 0 1600x900x24" "$GODOT" --fixed-fps 60 --audio-driver Dummy --path . \
		-s res://tools/speed_test.gd -- out="$OUT/drawn.json" version="$VERSION" > "$OUT/log.txt" 2>&1 \
		|| { tail -30 "$OUT/log.txt"; exit 1; }
fi
"$GODOT" --headless --path . -s res://tools/speed_report.gd -- version="$VERSION" \
	date="$(git log -1 --format=%cI)" label="$LABEL" "$OUT"/[0-9]*.json $(ls "$OUT"/drawn.json 2> /dev/null || true)
