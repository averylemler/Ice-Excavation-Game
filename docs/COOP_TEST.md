# Playing co-op with a friend (two computers)

Co-op is player-hosted: one computer **hosts** (its pit is the shared pit) and the friend **joins**. Up to 4 players. Your friend's own saved pit is kept; they go back to it when they leave.

## 1. Same game on both computers
0. **Easier, with the Windows version:** unzip the same Frostbound zip on both computers, start `Frostbound.exe`, and click **Co-op with a friend** as in step 4 (F3 is not in that version).
1. On **both** computers, install **Godot 4.7.2** (the standard version, not .NET) from godotengine.org.
2. On both, download the **same version** of the game: on GitHub, pick the same branch (for example `main`), then **Code > Download ZIP**. Unzip it.
3. Open Godot, click **Import**, pick the game's `project.godot`, and let it import (a minute the first time).
4. Press **F5** to play. On the title screen click **Co-op with a friend**. At the bottom it shows a **Game version code** (8 characters). It must be the same on both computers. If it isn't, one of you has a different download.

## 2. Are you on the same network?
- **Same house / same Wi-Fi:** skip to step 3.
- **Different places (over the internet):** use **Tailscale**, a free app that makes two computers act as if they were on the same Wi-Fi. No router setup.
  1. Both of you install Tailscale from tailscale.com/download and sign in.
  2. The host invites the friend to their Tailscale network: in the Tailscale admin page (login.tailscale.com), **Users > Invite users** (or share the host's computer with the friend: **Machines > the host's computer > Share**).
  3. On the host's computer, the Tailscale icon shows its address. It starts with **100.** (for example `100.101.102.103`). That is the address the friend types.

## 3. Host
1. On the host computer: title screen > **Co-op with a friend** > **Host your saved Large pit** (if you have one) or **Host a new Large pit**. Co-op always uses a Large pit.
2. Once the pit loads, a message at the top shows **"Hosting. Friends join: ..."** with the addresses to give your friend. You can see it again any time: **Tab > Co-op**.
3. **Windows will probably ask about the firewall.** Click **Allow access** and tick **Private networks**. If you missed it, see Troubleshooting.

## 4. Join
1. On the friend's computer: title screen > **Co-op with a friend**, type the host's address (`192.168...` on the same Wi-Fi, or the `100....` Tailscale address), and click **Join**.
2. Your own pit loads first, then the host's pit replaces it. On a slow computer that can take 10 to 20 seconds. The friend's name tag ("Host" or "Friend") floats over each player.
3. You can also join from inside the game: **Tab > Co-op**, type the address, **Join**.

## 5. What to try
- Both dig the same spot: the ice disappears on both screens.
- One sells ice or buys an upgrade: money matches on both screens.
- Walk around: you see each other move, with name tags.
- The friend leaves (**Tab > Co-op > Leave co-op game**) and joins again: they get the current pit.
- Press **F3** on either computer for the debug overlay; the **Co-op** panel shows status, players and how long the last sync took. A screenshot of it is the most useful thing to send if something breaks.

## Troubleshooting
- **"Could not reach the host"**
  - Check the address. Same Wi-Fi: the host's `192.168...` address. Tailscale: the host's `100....` address.
  - The host must have pressed Host and be in the pit (not on the title screen).
  - Firewall on the host (Windows): Windows Security > Firewall & network protection > **Allow an app through firewall** > find Godot and tick **Private** (and **Public** if you use Tailscale and it still fails). The game uses **UDP port 24580**.
  - Guest Wi-Fi, school, office and hotel networks often block computers from talking to each other. Use Tailscale instead.
- **"The host has a different version of the game"**: the two computers have different downloads. Download the same branch again on both and compare the version codes.
- **"Host failed"**: another copy of the game is already hosting on that computer. Close it.
- **Testing on one computer first**: start two copies (Godot: Debug > Customize Run Instances > 2), host on one, join `127.0.0.1` on the other. `tools/lan_test.sh` does this automatically.

## Steam co-op (later)
Steam needs the GodotSteam plugin and the game registered on Steam (or the test App ID 480 in `data/steam_config.tres`), with Steam running and both of you signed in as Steam friends. Then: **Host on Steam** on one computer, **Invite friends** or the friend's **Join** button on the other. Tailscale or the same Wi-Fi is the simpler first test.
