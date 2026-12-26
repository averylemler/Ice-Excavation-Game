# Settings

The player's own settings: three volumes (everything, sound effects, wind and background), mouse sensitivity, graphics level (Low, Medium, High) and the unit ice is shown in (pounds by default, or kilograms; `core/ice_weight.gd` converts the game's litres for display). Kept in `user://settings.cfg` on this PC only. They are never saved with a pit or sent to other players.

| File | Job |
|---|---|
| `game_settings.gd` | `GameSettings.current()`: loads, saves and changes the values, emits `changed`; `apply_graphics()` sets render scale, MSAA, SSAO, glow and shadows |
| `graphics_preset.gd` (+ `data/settings/settings_config.tres`) | What each graphics level turns on or off, including the ice shader's `detail` |
| `settings_config.gd` | Defaults and the sensitivity range |
| `settings_panel.gd` | The sliders, the graphics picker and Show all controls, in a scroll box (title screen, Pit menu > Settings) |
| `settings_cheats.gd` | `graphics 0/1/2`, `volume 0-100` |

**Debug:** F3 "Settings" panel (graphics level, what it turns on, FPS).
**Lag:** try `graphics 1` or `graphics 0` and watch the FPS in that panel. The ice shader is the big GPU cost (DECISIONS 2026-12-08).
