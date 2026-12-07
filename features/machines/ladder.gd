class_name Ladder
extends Node3D
## One ladder standing in the pit. Shows rails and rungs, has a climb zone
## (Area3D on layer LADDER that players look for) and a thin backboard you can
## press E on to take it down. Built by MachineView from MachineService data.
## Must NOT change game state: it only emits take_down_requested.

## The player pressed E on this ladder.
signal take_down_requested(index: int)

const WIDTH: float = 0.55
const RUNG_SPACING: float = 0.3

var index: int = 0


## Builds the ladder: foot in world space, facing yaw, height in metres.
## top_extra = how much of the height sticks out above the ice surface.
func setup(p_index: int, foot: Vector3, yaw: float, height: float, offset: float, top_extra: float,
		wood: Material) -> void:
	index = p_index
	name = "Ladder%d" % index
	rotation.y = yaw
	position = foot + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, -offset)
	for side: float in [-1.0, 1.0]:
		_mesh(Vector3(0.05, height, 0.05), Vector3(side * WIDTH * 0.5, height * 0.5, 0.0), wood)
	var y: float = RUNG_SPACING
	while y < height:
		_mesh(Vector3(WIDTH, 0.04, 0.04), Vector3(0.0, y, 0.0), wood)
		y += RUNG_SPACING
	# Climb zone in front of the ladder (toward the player who placed it).
	var zone: Area3D = Area3D.new()
	zone.collision_layer = PhysicsLayers.LADDER
	zone.collision_mask = 0
	zone.monitoring = false
	var zone_shape: CollisionShape3D = CollisionShape3D.new()
	var zone_box: BoxShape3D = BoxShape3D.new()
	zone_box.size = Vector3(WIDTH + 0.3, height + 0.2, 0.8)
	zone_shape.shape = zone_box
	zone_shape.position = Vector3(0.0, (height + 0.2) * 0.5, 0.4)
	zone.add_child(zone_shape)
	add_child(zone)
	# Backboard to press E on; it stops at the surface so you can step off the top.
	var board: Interactable = Interactable.new()
	board.prompt = "Press E to take the ladder down"
	var board_shape: CollisionShape3D = CollisionShape3D.new()
	var board_box: BoxShape3D = BoxShape3D.new()
	var board_h: float = maxf(0.3, height - top_extra)
	board_box.size = Vector3(WIDTH, board_h, 0.06)
	board_shape.shape = board_box
	board_shape.position = Vector3(0.0, board_h * 0.5, -0.05)
	board.add_child(board_shape)
	add_child(board)
	board.interacted.connect(func() -> void: take_down_requested.emit(index))


func _mesh(size: Vector3, at: Vector3, material: Material) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = box
	view.material_override = material
	view.position = at
	add_child(view)
