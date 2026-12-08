class_name Museum
extends Node3D
## The owl curator's museum on the side of the camp deck (Avery: "already
## built off to the side of camp"). A small columned building put up around
## the find board, so every freed find that flies onto the board lands in the
## museum. The owl "buys" each freed find: SpecimenService already pays the
## find's bonus when it is freed; the owl announces it in a speech bubble.
## Lives as a child of the FindBoard, so it moves with the board.
## READ-ONLY view: listens to SpecimenService; changes no game state.

const STONE: Color = Color(0.86, 0.87, 0.9)
const ROOF: Color = Color(0.42, 0.5, 0.62)
const FLOOR: Color = Color(0.55, 0.42, 0.3)
const COLUMNS: int = 2  # only at the corners, so they never hide the board

@export var config: MuseumConfig

var owl: OwlCurator = OwlCurator.new()

var _board: FindBoard = null
var _inside: AABB = AABB()  # board-local box the building is built around
var _idle_left: float = 0.0
var _line: int = 0


func _process(delta: float) -> void:
	_idle_left -= delta
	if _idle_left <= 0.0 and owl.speaking == "" and not config.idle_lines.is_empty():
		owl.say(config.idle_lines[_line % config.idle_lines.size()], config.speech_seconds)
		_line += 1
		_idle_left = config.idle_every_seconds


## Builds the museum around `board` and lets the owl buy every freed find.
func bind(board: FindBoard, specimens: SpecimenService) -> void:
	assert(config != null, "Museum needs a MuseumConfig")
	_board = board
	name = "Museum"
	board.add_child(self)
	_inside = _board_box(board)
	_build()
	specimens.specimen_freed.connect(_on_freed)
	_idle_left = config.idle_every_seconds * 0.25


## Where a visitor stands to look at the board (world, for the teleport cheat).
func visitor_spot() -> Vector3:
	return to_global(Vector3(_inside.get_center().x, 0.1, _inside.end.z + config.front_depth + 1.2))


## Lines for the debug overlay's museum panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"finds on display %d" % _board.shown_count(),
		"building %.1f x %.1f m, owl says: %s" % [_inside.size.x + config.side_margin * 2.0,
				_inside.size.z + config.front_depth, owl.speaking if owl.speaking != "" else "(quiet)"]])


func _on_freed(definition: SpecimenDefinition, _condition: float, bonus: int) -> void:
	if config.buy_lines.is_empty():
		return
	var line: String = config.buy_lines[_line % config.buy_lines.size()]
	_line += 1
	owl.say(line % [definition.display_name, Format.money(bonus)], config.speech_seconds)
	_idle_left = config.idle_every_seconds


func _build() -> void:
	var m: float = config.side_margin
	var left: float = _inside.position.x - m
	var right: float = _inside.end.x + m
	var back: float = _inside.position.z - 0.25
	var front: float = _inside.end.z + config.front_depth
	var top: float = _inside.end.y + config.head_room
	var width: float = right - left
	var mid_x: float = (left + right) * 0.5
	var stone: StandardMaterial3D = ShapeKit.mat(STONE, 0.7)
	var roof: StandardMaterial3D = ShapeKit.mat(ROOF, 0.8)
	ShapeKit.box(self, Vector3(width, 0.06, front - back), ShapeKit.mat(FLOOR, 0.9), Vector3(mid_x, 0.03, (back + front) * 0.5))
	ShapeKit.box(self, Vector3(width, top, 0.15), stone, Vector3(mid_x, top * 0.5, back - 0.075))  # back wall
	for x: float in [left, right]:  # side walls
		ShapeKit.box(self, Vector3(0.15, top, front - back - 0.4), stone, Vector3(x, top * 0.5, (back + front - 0.4) * 0.5))
	for i: int in COLUMNS:
		var x: float = lerpf(left + 0.2, right - 0.2, float(i) / (COLUMNS - 1))
		ShapeKit.cylinder(self, 0.13, 0.15, top, stone, Vector3(x, top * 0.5, front - 0.2))
		ShapeKit.box(self, Vector3(0.38, 0.1, 0.38), stone, Vector3(x, top - 0.05, front - 0.2))
		ShapeKit.box(self, Vector3(0.38, 0.1, 0.38), stone, Vector3(x, 0.11, front - 0.2))
	ShapeKit.box(self, Vector3(width + 0.4, 0.35, front - back + 0.5), stone, Vector3(mid_x, top + 0.17, (back + front) * 0.5))
	for s: float in [-1.0, 1.0]:  # pitched roof
		var slab: MeshInstance3D = ShapeKit.box(self, Vector3(width + 0.6, 0.1, (front - back) * 0.6), roof,
				Vector3(mid_x, top + 0.55, (back + front) * 0.5 + s * (front - back) * 0.26))
		slab.rotation.x = s * 0.45
	ShapeKit.box(self, Vector3(width * 0.6, 0.5, 0.05), ShapeKit.mat(ROOF.darkened(0.3), 0.8),
			Vector3(mid_x, top + 0.2, front + 0.26))
	ShapeKit.label(self, "OWL MUSEUM OF THE ICE", 64, Vector3(mid_x, top + 0.2, front + 0.29))
	owl.model = config.owl_model
	add_child(owl)
	owl.position = Vector3(_inside.end.x + config.owl_from_corner.x - m * 0.5, 0.06, _inside.end.z + config.owl_from_corner.y)
	owl.rotation.y = -0.5  # turned a little toward the middle of the room
	_add_solid(Vector3(width, top, 0.15), Vector3(mid_x, top * 0.5, back - 0.075))
	for x: float in [left, right]:
		_add_solid(Vector3(0.15, top, front - back - 0.4), Vector3(x, top * 0.5, (back + front - 0.4) * 0.5))


# Walls players can't walk through.
func _add_solid(size: Vector3, at: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	add_child(body)


# Box around the board's own meshes (its back panel, legs and shelves), in
# the board's space.
static func _board_box(board: FindBoard) -> AABB:
	var box: AABB = AABB(Vector3(-1.0, 0.0, -0.1), Vector3(2.0, 2.0, 0.3))
	var first: bool = true
	for child: Node in board.get_children():
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b: AABB = mi.transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
