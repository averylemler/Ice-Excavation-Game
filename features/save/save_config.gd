class_name SaveConfig
extends Resource
## How often the game saves and how many backups it keeps. Edit
## data/save/save_config.tres.

## Seconds between automatic saves.
@export var autosave_seconds: float = 120.0
## Backups kept of the pit you are playing, newest first.
@export var backups_kept: int = 5
## Minutes between two of those backups (saves in between only replace the save).
@export var backup_minutes: float = 10.0
## Backups kept of pits that a new pit replaced.
@export var old_pits_kept: int = 3
