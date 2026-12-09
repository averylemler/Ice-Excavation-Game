# Caves

Hidden caves in the pit ice, each with a treasure chest (Avery). Section 6.22.

| File | Job |
|---|---|
| `cave_layout.gd` | Where this pit's caves are and their shape (a chain of round rooms with a flat floor), from the pit's seed. Pure functions; same caves on every PC |
| `cave_service.gd` | Host authority for which chests are open and what they gave (`request_open` -> `_apply_open` -> `_on_open_applied`). Save section `caves`, sent to joining players, reset by a new pit |
| `cave_config.gd` (+ `data/caves/cave_config.tres`) | How many caves (one per `cave_spacing` m square per layer from `first_layer`), room sizes, chest light, money once every hidden upgrade is found |
| `cave_chest.gd` | One chest (placeholder shapes, warm light that glows through the ice), E to open |
| `cave_view.gd` | Makes the chests (child of the PitTerrain, pit space), "you broke into a hidden cave" for the local player. Read-only |
| `cave_cheats.gd` | `cave_list`, `cave_goto <n>`, `cave_open <n>` |

- Caves are carved out of the ice when a pit is made (`levels/pit_site_hazards.gd`), from Firn down, away from finds, mounds, the camp and the rim. A loaded pit's saved ice already has them.
- Each chest gives the next **hidden upgrade** the team doesn't have (`data/upgrades/caves/*.tres`, `hidden = true`, never in the shop): Miner's Thermos, Prospector's Gloves, Explorer's Satchel, Lucky Ice Charm, Spare Beams, Frost Lantern. Once all are found, chests hold money (`money_reward` x the layer's value).

**Debug:** F3 "Caves" panel (caves, open chests, hidden upgrades left).
