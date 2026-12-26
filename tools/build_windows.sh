#!/usr/bin/env bash
# Builds the Windows version of the game: a folder (and a zip of it) that runs
# on a PC without Godot. The version comes from project.godot (config/version).
#   GODOT=/path/to/godot tools/build_windows.sh [output folder, default build/]
# Needs Godot 4.7.2 and its export templates (editor: Editor > Manage Export
# Templates > Download and Install).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
OUT="$(mkdir -p "${1:-build}" && cd "${1:-build}" && pwd)"
VERSION="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
NAME="Frostbound-$VERSION-windows"
DIR="$OUT/$NAME"
[ -n "$VERSION" ] || { echo "No config/version in project.godot"; exit 1; }
grep -q "product_version=\"$VERSION.0\"" export_presets.cfg \
	|| { echo "export_presets.cfg has another version than project.godot ($VERSION): change file_version and product_version"; exit 1; }

rm -rf "$DIR" "$OUT/$NAME.zip"
mkdir -p "$DIR/licences"
"$GODOT" --headless --path . --import >/dev/null 2>&1
LOG="$OUT/export.log"
"$GODOT" --headless --path . --export-release "Windows Desktop" "$DIR/Frostbound.exe" >"$LOG" 2>&1 || { tail -20 "$LOG"; exit 1; }
[ -s "$DIR/Frostbound.exe" ] && [ -s "$DIR/Frostbound.pck" ] || { tail -20 "$LOG"; echo "Export failed"; exit 1; }

# Play the finished build for a while, without a window: opens a pit and waits.
# Release builds crash on mistakes the editor only warns about (BUGS B-062).
# Needs the Linux release template; skipped (loudly) without it.
LINUX_TEMPLATE="$(ls "${XDG_DATA_HOME:-$HOME/.local/share}"/godot/export_templates/4.7.2.stable/linux_release.x86_64 2>/dev/null || true)"
if [ "$(uname -s)" = Linux ] && [ -n "$LINUX_TEMPLATE" ]; then
	TRIAL="$(mktemp -d)"
	cp "$LINUX_TEMPLATE" "$TRIAL/Frostbound"
	ln -s "$DIR/Frostbound.pck" "$TRIAL/Frostbound.pck"
	printf '[application]\nrun/main_scene="res://levels/pit_site.tscn"\n' > "$TRIAL/override.cfg"
	CODE=0
	(cd "$TRIAL" && XDG_DATA_HOME="$TRIAL/data" timeout 60 ./Frostbound --headless > out.txt 2>&1) || CODE=$?
	# 124 = still running when the time was up, which is what we want.
	if [ "$CODE" != 124 ] || ! grep -q "Built pit" "$TRIAL/out.txt"; then
		tail -20 "$TRIAL/out.txt"; echo "The build does not run (exit $CODE)"; exit 1
	fi
	echo "Trial run fine: a pit opened and kept running"
	rm -rf "$TRIAL"
else
	echo "NOT TRIED: no Linux release template here, so nobody has run this build yet"
fi
"$GODOT" --headless --path . -s res://tools/write_licences.gd -- "$DIR/licences/godot.txt" >/dev/null 2>&1
[ -s "$DIR/licences/godot.txt" ] || { echo "No engine licence text"; exit 1; }
cp assets/fonts/OFL-*.txt "$DIR/licences/"

cat > "$DIR/READ ME FIRST.txt" <<TXT
FROSTBOUND (working title), version $VERSION

To play:
1. Unzip the whole folder first (right-click the zip > Extract All).
2. Open the folder and double-click Frostbound.exe.
   Keep Frostbound.pck next to it: the game is in that file.
3. Windows may say "Windows protected your PC", because this test version is
   not signed. Click More info > Run anyway.

Your saves are in the same place as when you play from Godot, so your pit
carries over. In the game: Settings > Open the saves and logs folder.
If the game crashes, start it again: it tells you where the crash report is.
TXT
sed -i 's/$/\r/' "$DIR/READ ME FIRST.txt"
(cd "$OUT" && zip -qr "$NAME.zip" "$NAME")
du -h "$OUT/$NAME.zip"
