# Co-op

Hosting, joining and leaving a co-op game from the dig site, and sending the whole dig to a player who joins. Section 6.7 (Player) and 6.8 (Networking) of `docs/ARCHITECTURE.md`.

| File | Job |
|---|---|
| `coop_service.gd` | `request_host()`, `request_join(address)` (LAN), `request_host_steam()`, `request_join_steam(lobby)`, `request_invite()`, `request_leave()`; late-join sync (host sends save sections, client applies them); back to your own dig after leaving |
| `coop_cheats.gd` | Console: `host`, `join <address>`, `leave`, `steam_host`, `steam_join <lobby id>`, `steam_friends` |

**UI:** the Dig menu's Co-op tab (`features/ui/menus/coop_tab.gd`).

**Debug:** F3 "Co-op" panel shows status, peers and the size/time of the last dig sync.

**Test:** `tools/lan_test.sh` runs a host and a client on one machine and checks they end with the same ice, money, level, player position and held tool. `LAN_LEVEL=woolly_mammoth tools/lan_test.sh` tests a big, dug-out block.

**Steam:** `request_host_steam()`, `request_join_steam(lobby)`, `request_invite()`; the lobby work is in `features/networking/steam/`.

**Known gaps:** friends don't see your swing animation or names yet.
