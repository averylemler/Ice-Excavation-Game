# Save

Saves and loads the dig. Section 6.10. Autoload `SaveService`.

| File | Job |
|---|---|
| `save_service.gd` | Save on quit / every 2 min / on freed; load at start; corrupt saves renamed `.bad` |
| `save_migrations.gd` | Upgrades old save formats step by step |
| `save_cheats.gd` | `save_now`, `save_dump`, `save_delete` |

Save file: `user://saves/slot_1.save` (on Windows: `%APPDATA%/Godot/app_userdata/<project name>/saves/`).
