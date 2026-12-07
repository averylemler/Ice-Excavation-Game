# Scanner

The Find Scanner (Avery's idea): press **R** and buried finds near you glow through the ice for a few seconds. Section 6.15.

| File | Job |
|---|---|
| `scanner.gd` | Scans around the local player, adds glowing copies of each find's meshes, fades them out; range from the best scanner the team owns |
| `scanner_glow.gdshader` | The glow (drawn on top of the ice, brighter at the edges) |
| `scanner_config.gd` (+ `data/scanner/scanner_config.tres`) | Which upgrades unlock which range (8 m, 16 m, whole pit), glow time, recharge time, colour |

Upgrades: `data/upgrades/pit/scanner_1.tres` to `scanner_3.tres` ($400, $6,000, $60,000).
It changes no game state (only what this player sees), so nothing is sent over the network.
**Debug:** F3 "Scanner" panel; cheat `scan` lights up every buried find without a scanner.
