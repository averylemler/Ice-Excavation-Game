# Inventory (the pack)

Litres of chipped ice each player carries. Fills when you chip, empties when you sell. Full pack = can't chip. Section 6.4.

| File | Job |
|---|---|
| `inventory_service.gd` | Authority for packs (`host_add_ice`, `host_remove_ice`) |
| `inventory_config.gd` (+ `data/inventory_config.tres`) | Base pack capacity |
| `inventory_cheats.gd` | `fill_pack` |
