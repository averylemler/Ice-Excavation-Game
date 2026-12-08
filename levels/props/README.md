# Level props

Scenery and object looks for the dig site. Tripo models (see `docs/CREDITS.md`) where we have them, simple shapes elsewhere. No scripts.

| File | What |
|---|---|
| `dig_site_props.tscn` | Mountains (one Tripo range placed 9 times, sunk so its cut edges stay under the snow), expedition tent, heater light, flags, snow drifts, falling snow |
| `dig_here_sign.tscn` | Wooden "DIG HERE" sign put at the mound nearest camp |
| `shop_table_model.tscn` | Tripo work table with tools + "TOOL SHOP" sign |
| `bear_stand_model.tscn`, `polar_bear_model.tscn`, `owl_curator_model.tscn` | Tripo models used by `data/village/village_config.tres` and `data/museum/museum_config.tres`: origin at the feet or base centre, facing +Z, in metres (stand about 2.2 m long, bear 2.2 m tall, owl 0.6 m) |

Swap any of these for real art by replacing the meshes; nothing in code refers to their insides.
