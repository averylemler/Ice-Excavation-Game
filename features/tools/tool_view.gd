class_name ToolView
extends Node3D
## First-person look of the held tool (model from ToolModels, rebuilt when the
## tool changes, held as ToolDefinition.held_pose() says) plus the swing animation: hand tools stab, swinging tools
## arc, the saw pushes and pulls, power tools shake, heat tools hum
## (ToolDefinition.motion). Purely cosmetic. Must NOT affect gameplay.

@export var tool_user: ToolUser

var _tween: Tween = null
var _rest: Transform3D = Transform3D.IDENTITY
var _model: Node3D = null


func _ready() -> void:
	_rest = transform
	tool_user.swung.connect(_on_swung)
	tool_user.equipped.connect(_on_equipped)
	if tool_user.tool != null:
		_on_equipped(tool_user.tool)


func _on_equipped(tool: ToolDefinition) -> void:
	if _model != null:
		_model.queue_free()
	_model = ToolModels.build(tool.model)
	_model.transform = tool.held_pose()
	add_child(_model)


func _on_swung(tool: ToolDefinition, _hit: bool) -> void:
	if _tween != null:
		_tween.kill()
	transform = _rest
	_tween = create_tween()
	var rest_x: float = _rest.basis.get_euler().x
	if tool.melts:  # heat tools: a small steady hum, no swing
		_tween.tween_property(self, "position:x", _rest.origin.x + 0.004, 0.04)
		_tween.tween_property(self, "position", _rest.origin, 0.06)
	elif tool.motion == ToolDefinition.Motion.STAB:  # toothpick, spoon, chisel: a short forward stab
		_tween.tween_property(self, "position:z", _rest.origin.z - 0.08, 0.05)
		_tween.tween_property(self, "position:z", _rest.origin.z, 0.09)
	elif tool.motion == ToolDefinition.Motion.SWING:  # picks: a full swing
		_tween.tween_property(self, "rotation:x", rest_x - 0.9, 0.06)
		_tween.tween_property(self, "rotation:x", rest_x, 0.14)
	elif tool.motion == ToolDefinition.Motion.SAW:  # hand saw: a quick push and pull
		_tween.tween_property(self, "position:z", _rest.origin.z - 0.06, 0.06)
		_tween.tween_property(self, "position:z", _rest.origin.z + 0.03, 0.08)
		_tween.tween_property(self, "position:z", _rest.origin.z, 0.06)
	else:  # power tools: push in and rattle
		_tween.tween_property(self, "position:z", _rest.origin.z - 0.05, 0.03)
		_tween.tween_property(self, "position:x", _rest.origin.x + 0.01, 0.03)
		_tween.tween_property(self, "position", _rest.origin, 0.06)
