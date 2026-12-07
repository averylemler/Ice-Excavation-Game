class_name RumorLetter
extends Resource
## One letter delivered to camp (by mail or a snowbird), with a rumor that
## points the team deeper. One .tres per letter in data/rumors/.
## Read-only data. Must NOT contain logic.

enum Trigger { PIT_STARTED, LAYER_REACHED, ALL_FINDS_FREED }

@export var id: StringName = &""
## Letters are listed in this order.
@export var order: int = 0
@export var sender: String = ""
@export var title: String = ""
@export_multiline var body: String = ""
@export var trigger: Trigger = Trigger.PIT_STARTED
## For LAYER_REACHED: the layer index (0 = top) whose first chip delivers it.
@export var layer: int = 0
