class_name Snowbird
extends Node3D
## The snowbird that brings letters (Avery: "maybe a snowbird drops off
## letters"). Cosmetic only, on every PC: when a letter arrives it flies in
## from the distance, lands on the camp deck for a moment and flies away.
## Built from simple shapes (placeholder art). Must NOT change game state.

const FLY_IN_SECONDS: float = 3.0
const PERCH_SECONDS: float = 1.5
const FLY_OUT_SECONDS: float = 2.5
const FLAP_SPEED: float = 14.0

var _wings: Array[Node3D] = []
var _path: Array[Vector3] = []
var _time: float = 0.0


func _ready() -> void:
	visible = false
	var white: StandardMaterial3D = StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.97, 1.0)
	var dark: StandardMaterial3D = StandardMaterial3D.new()
	dark.albedo_color = Color(0.15, 0.15, 0.2)
	_part(SphereMesh.new(), Vector3(0.16, 0.13, 0.26), Vector3.ZERO, white)
	_part(SphereMesh.new(), Vector3(0.11, 0.11, 0.11), Vector3(0.0, 0.08, -0.14), white)
	_part(PrismMesh.new(), Vector3(0.03, 0.03, 0.05), Vector3(0.0, 0.08, -0.21), dark).rotation.x = -PI * 0.5
	var note: Node3D = _part(BoxMesh.new(), Vector3(0.06, 0.02, 0.04), Vector3(0.0, -0.08, 0.02), white)
	note.rotation.z = 0.3
	for side: float in [-1.0, 1.0]:
		var pivot: Node3D = Node3D.new()
		pivot.position = Vector3(side * 0.06, 0.03, 0.0)
		add_child(pivot)
		var wing: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.24, 0.015, 0.12)
		wing.mesh = box
		wing.material_override = white
		wing.position = Vector3(side * 0.12, 0.0, 0.0)
		pivot.add_child(wing)
		pivot.set_meta(&"side", side)
		_wings.append(pivot)


## Flies in to land at `perch` (world), waits, then flies off.
func deliver(perch: Vector3) -> void:
	var away: Vector3 = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
	if away == Vector3.ZERO:
		away = Vector3.FORWARD
	_path = [perch + away * 35.0 + Vector3.UP * 14.0, perch, perch - away * 35.0 + Vector3.UP * 16.0]
	_time = 0.0
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var from: Vector3
	var to: Vector3
	var t: float
	var flying: bool = true
	if _time < FLY_IN_SECONDS:
		from = _path[0]; to = _path[1]; t = _time / FLY_IN_SECONDS
		t = 1.0 - (1.0 - t) * (1.0 - t)  # slow down to land
	elif _time < FLY_IN_SECONDS + PERCH_SECONDS:
		from = _path[1]; to = _path[1]; t = 1.0
		flying = false
	elif _time < FLY_IN_SECONDS + PERCH_SECONDS + FLY_OUT_SECONDS:
		from = _path[1]; to = _path[2]; t = (_time - FLY_IN_SECONDS - PERCH_SECONDS) / FLY_OUT_SECONDS
		t = t * t  # speed up taking off
	else:
		visible = false
		return
	global_position = from.lerp(to, t)
	if from != to:
		look_at(global_position + (to - from).normalized() * Vector3(1, 0.3, 1), Vector3.UP)
	for wing: Node3D in _wings:
		var side: float = wing.get_meta(&"side")
		wing.rotation.z = side * (sin(_time * FLAP_SPEED) * 0.8 if flying else -0.2)


func _part(mesh: PrimitiveMesh, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.scale = size
	node.position = at
	node.material_override = material
	add_child(node)
	return node
