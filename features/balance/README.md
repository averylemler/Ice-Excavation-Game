# Balance scorecard

Simulated players play whole pits with the game's real numbers, and each rule about how the game should feel gets pass, warn or fail. A dev tool: nothing here runs in the game.

**Run it** after a balance change (about half a minute): `tools/balance_scorecard.sh "what changed"`. Set `GODOT` if your Godot program isn't called `godot`. It adds the run to `docs/balance/history.json` and rewrites `docs/balance/scorecard.html`, which opens in any browser.

**Change a rule:** edit its file in `data/balance/rules/`. `low` to `high` passes, `warn_low` to `warn_high` warns, anything else fails. One number per ice layer, or a single one for the whole game; `nan` means no target in that layer. Set `source` to `Avery` once Avery has agreed to it.

**Add a rule:** add a file, and if it needs a new measure, a function in `balance_judge.gd` listed in `measures`.

| File | Does |
|---|---|
| `balance_world.gd` | Loads the game's data files and measures litres per chip in real pit ice |
| `balance_player.gd` | One playthrough: picks a find, digs, carries, sells |
| `balance_shop.gd` | What it buys next |
| `balance_crew.gd` | Bears, robots, hopper, block line, wages |
| `balance_run.gd` | State and log of one playthrough |
| `balance_judge.gd` | Measures and verdicts |
| `balance_config.gd`, `balance_style.gd`, `balance_rule.gd` | Data types for `data/balance/` |

**Not simulated:** caves, chests, cave-ins, nights (assumed slept through), bear artists, co-op. Saw speed is worked out from its numbers. Time spent walking depends most on the guesses in `balance_config.tres`.
