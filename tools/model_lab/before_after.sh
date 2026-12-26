#!/usr/bin/env bash
# Before and after pictures of every model a change touches, taken in the
# game's own light, plus a report. Your files are not touched: the old version
# is checked out into a temporary folder.
#   tools/model_lab/before_after.sh <old version> <output folder> [options]
#   e.g. tools/model_lab/before_after.sh origin/main /tmp/proof
# Options:
#   --all          compare pictures of all models, also ones whose shape and
#                  colours are the same (proves a speed-up or a shader change
#                  looks identical)
#   --only=<text>  only models whose id contains this
#   --times=day,dusk,night   (default day)
#   --views=front,back       (default front,back)
#   --name=<text>  what to call the new version in the report
# GODOT=/path/to/godot picks the engine. Needs a display; without one it uses
# xvfb-run.
set -euo pipefail

old="${1:?old version, e.g. origin/main}"
out="${2:?output folder}"
shift 2
all=0; only=""; name=""; times="day"; views="front,back"
for arg in "$@"; do
	case "$arg" in
		--all) all=1 ;;
		--only=*) only="${arg#*=}" ;;
		--name=*) name="${arg#*=}" ;;
		--times=*) times="${arg#*=}" ;;
		--views=*) views="${arg#*=}" ;;
		*) echo "unknown option $arg" >&2; exit 2 ;;
	esac
done

godot="${GODOT:-godot}"
here="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
old_name="$(git -C "$here" rev-parse --short "$old")"
new_name="$(git -C "$here" rev-parse --short HEAD)"
[ -z "$(git -C "$here" status --porcelain)" ] || new_name="$new_name + your changes"
[ -z "$name" ] || new_name="$name"
mkdir -p "$out/before" "$out/after"
out="$(cd "$out" && pwd)"
# Pictures of an earlier run in this folder would mix with the new ones.
rm -f "$out"/before/*.png "$out"/after/*.png "$out"/before/scan.json "$out"/after/scan.json "$out"/changed.txt "$out"/frames.json

screen=()
if [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && [ "$(uname)" = Linux ]; then
	screen=(xvfb-run -a)
fi
lab() { # <game folder> <job> <folder> [options]
	local game="$1"; shift
	"${screen[@]}" "$godot" --path "$game" --audio-driver Dummy --resolution 64x64 --fixed-fps 60 \
		-s res://tools/model_lab/lab.gd -- "$@"
}
both() { # <job> [options]: the same job in both versions at once
	local job="$1"; shift
	lab "$tmp/old" "$job" "$out/before" "$@" > "$out/before/$job.log" 2>&1 & local first=$!
	local good=0
	lab "$here" "$job" "$out/after" "$@" > "$out/after/$job.log" 2>&1 || good=1
	wait "$first" || good=1
	[ "$good" = 0 ] || { echo "The $job job had problems, see $out/before/$job.log and $out/after/$job.log" >&2; exit 1; }
}

tmp="$(mktemp -d)"
trap 'git -C "$here" worktree remove --force "$tmp/old" 2>/dev/null || true; rm -rf "$tmp"' EXIT
git -C "$here" worktree add --quiet --detach "$tmp/old" "$old"
# The old version is photographed with today's lab, and starts from today's
# imported files so only what differs is imported again.
rm -rf "$tmp/old/tools/model_lab"
cp -r "$here/tools/model_lab" "$tmp/old/tools/model_lab"
"$godot" --headless --path "$here" --import > "$out/after/import.log" 2>&1
cp -r "$here/.godot" "$tmp/old/.godot"
"$godot" --headless --path "$tmp/old" --import > "$out/before/import.log" 2>&1

both scan "--only=$only"
lab "$here" compare "$out" --list | grep -E "models changed"
pick=()
[ "$all" = 1 ] || pick=("--ids=$(cat "$out/changed.txt")")
if [ "$all" = 1 ] || [ -s "$out/changed.txt" ]; then
	both shots "--scan=$out/frames.json" "--only=$only" "--times=$times" "--views=$views" "${pick[@]}"
fi
lab "$here" compare "$out" "--before=$old_name" "--after=$new_name" | sed -n '/^# Before/,/^WARNING/{/^WARNING/!p}'
echo "Report and pictures: $out"
