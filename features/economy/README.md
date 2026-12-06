# Economy

The team wallet. The only place money changes. Section 6.5.

| File | Job |
|---|---|
| `economy_service.gd` | `request_sell`, `host_try_spend`, `host_add_money` |
| `wallet_state.gd` | Money (int) + last 50 changes; pure sell math (`sell_value`) |
| `economy_config.gd` (+ `data/economy.tres`) | Price per litre, starting money |
| `sell_station.gd` | The sell crate (press E) |
| `economy_cheats.gd` | `add_money <n>` |

**Debug:** F3 "Economy" panel shows the last changes and why (`sell`, `buy_upgrade`, `specimen_bonus`, `cheat`).
