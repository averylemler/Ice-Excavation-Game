# Ice Excavation (working title "Frostbound")

Co-op first-person game: chip a frozen creature out of a block of ice, sell the ice, buy better tools.
Built in **Godot 4.7.2** with GDScript. Milestone 1 = playable single-player prototype.

## Play it

1. Install **Godot 4.7.2** (standard version, not ".NET") from https://godotengine.org/download/archive/4.7.2-stable/
2. Download this repository (green **Code** button > **Download ZIP**, then unzip), or clone it.
3. Open Godot, click **Import**, pick the `project.godot` file in this folder, then **Import & Edit**.
   The first import takes a minute.
4. Press **F5** (or the play ▶ button, top right). The title screen opens: **Play** (or **Continue your pit**), pick a pit size (Small, Standard, Large), **Settings** (volume, mouse sensitivity, graphics), **Exit**. If the game lags, set Graphics to Medium or Low.

| Key | Does |
|---|---|
| W A S D / Space / Shift | Move / jump / sprint. Low steps are walked up; hold Space against a chest-high ledge to climb it |
| Mouse, left click (hold) | Look, chip ice. Saws (Hand Saw, Chainsaw): hold and drag to draw a line on the ice, let go to saw along it. A closed shape pops out as a block; E picks up blocks under 40 lbs, heavier ones must be sawn smaller |
| Mouse wheel, Q, or 1-9 | Switch tool. You keep every tool you buy: big ones for bulk ice, the toothpick for crevices next to the find |
| Tab | Dig menu: progress, Next dig, Get unstuck, replay levels, compendium, Co-op |
| E | Sell at the brown crate, open the shop at the blue table |
| Esc | Free the mouse (click to grab it again) |
| F3 | Debug overlay |
| ~ | Cheat console (type `help`) |

Your game saves automatically (on quit, every 2 minutes, and when a find is freed).
Cheats for testing: `unlock_all_levels`, `level 7`, `add_money 100000`, `specimen_reveal 90`. Type `save_delete` in the console and restart to begin fresh.

## Build the Windows version (runs without Godot)

`GODOT=/path/to/godot tools/build_windows.sh` makes `build/Frostbound-<version>-windows.zip`. It needs Godot's export templates (in the editor: **Editor** > **Manage Export Templates** > **Download and Install**). You can also press **Project** > **Export** > **Windows Desktop** in the editor. For a new version, change `config/version` in `project.godot` and the two version lines in `export_presets.cfg`.

The Windows version has no cheat console or F3 overlay. It uses the same saves as the game started from Godot.

## Try the open pit (prototype)

Instead of one block per level, dig out one big pit and find things buried in it. Your levels save is not touched.

1. Start the game, press **Tab**, and click **Try the open pit (prototype) >** (or type `pit` in the `~` console).
2. You start on the camp island in the middle. The ice around it is a round pit (Standard: about 38 m across), 23.5 m deep, in 7 layers. Each layer needs a better tool (the HUD shows the layer and what you need) and its ice pays more.
3. Three mounds of ice near camp each hold a small find: a good first dig. The top layer has a small find about every 8 m; deeper layers have bigger finds, further apart. A new pit puts them somewhere else.
4. Letters arrive at camp as you go deeper (a snowbird brings them; read them in **Tab** > **Letters**). They hint at what's below.

| Key | Does |
|---|---|
| L | Stand a ladder where you are (it reaches up past the top of the pit). Walk into it and hold W to climb (W while looking down, S or Ctrl to go down). E on its back takes it down |
| C | Place the ice compactor (after buying it): E on it squashes the ice in your pack to free space |
| E at the bucket | After buying the bucket lift: tip your pack in at the bottom of the pit; it goes up and sells by itself |
| R | Find Scanner (shop): buried finds near you glow through the ice for a few seconds |
| T | Rescue Tether (shop): the camp winch pulls you straight up to the deck |
| Tab | Pit menu: progress, Get unstuck, start a new pit, letters, co-op, back to the levels |

Cheats for testing: `add_money 100000`, `unlock_tools`, `give_machines` (lift, compactor, tether, scanners), `scan` (light up every find), `pit_finds` (where the finds are), `pit_goto_find 1`, `pit_shaft 4` (dig straight down), `pit_new`, `letter <id>`. The pit saves to its own file.

## Play co-op on the same network (LAN, up to 4 players)

**Two windows on one PC (to try it alone):**
1. In the Godot editor: **Debug** menu > **Customize Run Instances...** > tick **Enable Multiple Instances**, set the count to **2**, OK.
2. Press **F5**. Two game windows open.
3. Window 1: **Tab** > **Co-op** > **Host on LAN**. If Windows asks about the firewall, allow private networks.
4. Window 2: **Tab** > **Co-op** > leave the address as `127.0.0.1` > **Join**.
5. Both windows now dig the same block. Money, tools and the level are shared; each player has their own pack.

Co-op games use the **Large** pit: hosting is enabled once you are in a Large pit (Pit tab > Start a new pit > Large).

**Two PCs on the same network:** the host's Co-op tab shows its address (like `192.168.1.20`). The friend types that address and presses Join.

Leaving (**Leave co-op game**) takes a joined player back to their own dig; their own save is never changed by co-op. Only the host's game is saved. Console shortcuts: `host`, `join 127.0.0.1`, `leave`. For playing over the internet, see Steam below.

## Play co-op over Steam (internet, friends only)

For now the game uses Valve's free test app (App ID 480, "Spacewar"), so Steam shows you as playing Spacewar. Our real App ID goes in `data/steam_config.tres` later.

**One-time setup on each PC:**
1. Steam is running and signed in.
2. In the Godot editor, open the **AssetLib** tab (top middle), search **GodotSteam GDExtension**, press **Download**, then **Install** with every file ticked. It is free.
3. **Project** > **Reload Current Project**.

**Try it:** press **F5**, then **Tab** > **Co-op**. It should say "Signed in as (your Steam name)". Press **Host on Steam**, then **Invite friends** to open Steam's invite window. If the overlay doesn't show when running from the editor, friends can still join from their Steam friends list.

**With a friend:** Steam allows one account per PC, so the second player needs another PC and their own Steam account, and you two must be Steam friends. They open the game (the project with the plugin, or an exported build), then either press **Join (your name)** in their Co-op tab, or right-click you in the Steam friends list and choose **Join Game**.

Console shortcuts: `steam_host`, `steam_friends`, `steam_join <lobby id>`. The F3 "Steam" panel shows whether Steam is ready and who is in the lobby.

## Run the tests

```
godot --headless --path . -s res://tests/run_tests.gd
```

Speed test (how fast each version of the game runs): in the game press `~` and type `speed_test`, or `GODOT=/path/to/godot tools/speed_test.sh "What changed"`. Open `docs/speed/index.html` for the charts; `features/speed_test/README.md` explains the numbers.

Co-op smoke test (starts a host and a client on this machine and compares them): `GODOT=/path/to/godot tools/lan_test.sh`

## Build the game viewer

One web page to browse the pit, tech tree, finds and prices, with a list of gaps to look at. Build it again after changing anything in `data/`:

```
godot --path . -s res://tools/game_viewer.gd -- /path/to/game_viewer.html
```

Then open the file in any browser. On a machine with no screen, put `xvfb-run` in front and add `--rendering-driver opengl3`.

## Look at models without playing

`GODOT=/path/to/godot tools/model_lab/make_viewer.sh /tmp/viewer` builds a web page with every model in the game; `tools/model_lab/before_after.sh origin/main /tmp/proof` shows what a change did to them. See `tools/model_lab/README.md`.

## Where things are

Start with `docs/ARCHITECTURE.md`, section 5 ("Where is X coded"). Each folder in `features/` has its own README.
Design: `docs/GAME_DESIGN.md`. Plan: `docs/MILESTONE_1.md`. Why we chose things: `docs/DECISIONS.md`. Bugs we've fixed: `docs/BUGS.md`.
Rules for AI assistants working on the code: `CLAUDE.md`.
