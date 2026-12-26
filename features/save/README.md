# Save

Saves and loads the dig. Section 6.10. Autoload `SaveService`.

| File | Job |
|---|---|
| `save_service.gd` | When to save (quit, every 2 min, find freed) and what (one section per service); loads at start, from a backup if the save is damaged |
| `save_files.gd` | The files: safe writing, backups, old pits, going back to one, damaged saves renamed `.bad` |
| `save_config.gd` (+ `data/save/save_config.tres`) | Minutes between saves and backups, how many are kept |
| `save_migrations.gd` | Upgrades old save formats step by step |
| `save_cheats.gd` | `save_now`, `save_dump`, `save_delete`, `save_backups`, `save_break` |

Files in `user://saves/` (on Windows: `%APPDATA%/Godot/app_userdata/Ice Excavation (working title- Frostbound)/saves/`):
`pit_1.save`, `pit_1_backup_1..5.save` (same pit, newest first), `pit_1_old_pit_1..3.save` (pits a new pit replaced).
