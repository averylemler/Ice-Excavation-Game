class_name ToolRackView
extends Interactable
## The tool rack beside the tool shop (placeholder shapes: two posts, a back
## board with pegs and a "TOOL RACK" sign). Every tool the team hung on it
## shows on a peg as its tool model (ToolModels). E on it opens the tool
## rack screen (the level passes that to ToolRackPanel). Made a child of the
## shop table by PitSiteToolRack, so it moves with the shop.
## READ-ONLY: listens to ToolRackService.rack_changed.

var _config: ToolRackConfig = null
var _rack: ToolRackService = null
var _hung: Node3D = Node3D.new()


## Builds the rack and follows `rack`. Call once after adding to the tree.
func build(config: ToolRackConfig, rack: ToolRackService) -> void:
	name = "ToolRack"
	prompt = "Press E to open the tool rack (store, sell or delete tools)"
	_config = config
	_rack = rack
	position = config.offset_from_shop
	rotation_degrees.y = config.degrees
	var frame: StandardMaterial3D = ShapeKit.mat(config.frame_color, 0.85)
	var size: Vector2 = config.board_size
	var top: float = config.board_height + size.y
	for side: float in [-1.0, 1.0]:
		ShapeKit.box(self, Vector3(0.08, top + 0.05, 0.08), frame, Vector3(side * (size.x * 0.5 + 0.04), (top + 0.05) * 0.5, 0.0))
	ShapeKit.box(self, Vector3(size.x, size.y, 0.04), ShapeKit.mat(config.board_color, 0.9),
			Vector3(0.0, config.board_height + size.y * 0.5, -0.03))
	ShapeKit.box(self, Vector3(size.x + 0.16, 0.08, 0.1), frame, Vector3(0.0, top + 0.04, 0.0))
	var sign: Label3D = ShapeKit.label(self, "TOOL RACK", 64, Vector3(0.0, top + 0.18, 0.02))
	UiStyle.sign_text(sign, true)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(size.x + 0.16, top + 0.1, 0.3)
	shape.shape = box
	shape.position = Vector3(0.0, (top + 0.1) * 0.5, 0.0)
	add_child(shape)
	_hung.name = "Hung"
	add_child(_hung)
	rack.rack_changed.connect(_show_tools)
	GameSession.upgrades.tools_changed.connect(_show_tools)
	_show_tools()


## Tool ids hanging on the pegs, left to right (tests).
func shown_tools() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for child: Node in _hung.get_children():
		ids.append(str(child.get_meta(&"tool_id", "")))
	return ids


func _show_tools() -> void:
	for child: Node in _hung.get_children():
		_hung.remove_child(child)
		child.queue_free()
	var tools: Array[ToolDefinition] = _rack.racked_tools()
	var per_row: int = maxi(1, _config.pegs_per_row)
	var size: Vector2 = _config.board_size
	var rows: int = ceili(float(tools.size()) / per_row)
	for i: int in tools.size():
		var row: int = i / per_row
		var in_row: int = mini(per_row, tools.size() - row * per_row)
		var x: float = (float(i % per_row) - (in_row - 1) * 0.5) * _config.peg_spacing
		var y: float = _config.board_height + size.y * (1.0 - (row + 0.5) / maxf(rows, 1.0))
		var model: Node3D = ToolModels.build(tools[i].model)
		model.set_meta(&"tool_id", tools[i].id)
		model.scale = Vector3.ONE * _config.model_scale
		model.position = Vector3(x, y - 0.12 * _config.model_scale, 0.04)  # hangs from its peg, working end up
		_hung.add_child(model)
