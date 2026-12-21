#!/usr/bin/env bash
# Co-op smoke test: a host and a client on this machine over 127.0.0.1.
# Passes if both end with the same pit, the same ice, the same money,
# the client's chips and sale reached the host, and no script failed.
#   GODOT=/path/to/godot tools/lan_test.sh
set -u
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --path . -s res://tools/lan_test.gd -- host > /tmp/lan_host.log 2>&1 &
HOST=$!
"$GODOT" --headless --path . -s res://tools/lan_test.gd -- client > /tmp/lan_client.log 2>&1
wait $HOST
grep -E "STEP|RESULT" /tmp/lan_host.log /tmp/lan_client.log
H=$(grep "^RESULT host" /tmp/lan_host.log | sed 's/RESULT host //')
C=$(grep "^RESULT client" /tmp/lan_client.log | sed 's/RESULT client //')
if grep -hE "SCRIPT ERROR|crashed with signal" -A2 /tmp/lan_host.log /tmp/lan_client.log; then
  echo "LAN TEST FAILED: errors above"; exit 1
fi
if [ -n "$H" ] && [ "$H" == "$C" ] && echo "$H" | grep -q "peers=2"; then
  echo "LAN TEST PASSED: $H"
else
  echo "LAN TEST FAILED"; echo " host:   $H"; echo " client: $C"; exit 1
fi
