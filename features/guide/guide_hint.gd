class_name GuideHint
extends Resource
## One hint shown the first time something new turns up (Avery: teach the
## first 30 minutes). One .tres per hint in data/guide/hints/.
## Must NOT contain logic.

## Name it is remembered by, so it shows once per player (GameSettings.seen_hints).
@export var id: StringName = &""
## What sets it off: an event name from GuideTriggers, or "buy:<upgrade id>".
@export var triggers: Array[StringName] = []
@export var title: String = ""
@export_multiline var text: String = ""
## Input action whose key is shown, and what it does.
@export var action: StringName = &""
@export var action_text: String = ""
## Jumps ahead of the hints that are waiting (danger).
@export var urgent: bool = false
