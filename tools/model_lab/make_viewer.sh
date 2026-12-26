#!/usr/bin/env bash
# Builds the model viewer web page with today's models: every model as a .glb,
# pictures in the game's light by day and night, and the bears' paw steps.
#   tools/model_lab/make_viewer.sh <output folder> [before_after folder]
# Then open it through a small web server (browsers don't load models from
# plain files):  python3 -m http.server -d <output folder>
# GODOT=/path/to/godot picks the engine. Needs a display; without one it uses
# xvfb-run.
set -euo pipefail

out="${1:?output folder}"
changes="${2:-}"
godot="${GODOT:-godot}"
here="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$out/pictures"
out="$(cd "$out" && pwd)"
screen=()
if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && [ "$(uname)" = Linux ]; then
	screen=(xvfb-run -a)
fi
lab() { # <frames per second> <job> <folder> [options]
	local fps="$1"; shift
	"${screen[@]}" "$godot" --path "$here" --audio-driver Dummy --resolution 64x64 --fixed-fps "$fps" \
		-s res://tools/model_lab/lab.gd -- "$@"
}

"$godot" --headless --path "$here" --import > "$out/import.log" 2>&1
lab 60 web "$out"
pictures=("--scan=$out/models.json" --size=480x320 --type=jpg)
lab 60 shots "$out/pictures" "${pictures[@]}" --times=day & day=$!
lab 60 shots "$out/pictures" "${pictures[@]}" --times=night & night=$!
wait "$day"
wait "$night"
lab 240 steps "$out"
if [ -n "$changes" ]; then
	mkdir -p "$out/changes"
	cp "$changes/report.json" "$out/changes/"
	cp "$changes"/*.jpg "$out/changes/" 2>/dev/null || true  # none when nothing changed
fi
cp "$here/tools/model_lab/viewer/index.html" "$out/"
rm -f "$out/import.log"
echo "Viewer: $out/index.html"
