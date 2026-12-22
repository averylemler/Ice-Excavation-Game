class_name MachineView
extends Node3D
## Shows the pit machines from MachineService state: the ladders, the bucket
## lift (crane, rope and bucket riding up and down) and the ice compactor.
## Pressing E on them calls MachineService.request_*. Read-only otherwise.
## Must NOT change game state itself.

const CRANE_HEIGHT: float = 3.2
const BUCKET_SIZE: Vector3 = Vector3(0.8, 0.6, 0.8)

@export var wood_material: Material
@export var metal_material: Material
@export var machine_material: Material

var _service: MachineService = null
var _ladders: Node3D = Node3D.new()
var _crane: Node3D = Node3D.new()
var _rope: MeshInstance3D = MeshInstance3D.new()
var _bucket: Interactable = Interactable.new()
var _compactor: Interactable = Interactable.new()
var _crane_top: Vector3 = Vector3.ZERO  # world, where the rope hangs from
var _bucket_floor_y: float = 0.0
var _bucket_tween: Tween = null


## Connects to the service and builds the lift at `lift_world` (x, z of the
## rope, y = ice surface). Called once by the level.
func bind(service: MachineService, lift_world: Vector3) -> void:
	_service = service
	add_child(_ladders)
	_build_crane(lift_world)
	_build_compactor()
	service.ladders_changed.connect(_on_ladders_changed)
	service.bucket_changed.connect(_on_bucket_changed)
	service.compactor_changed.connect(_on_compactor_changed)
	_bucket.interacted.connect(service.request_load_bucket)
	_compactor.interacted.connect(service.request_compact)
	GameSession.upgrades.upgrade_purchased.connect(func(_id: StringName) -> void: refresh_unlocks())
	_on_ladders_changed(service.ladders)
	_on_compactor_changed(service.compactor_placed, service.compactor_pos, service.compactor_yaw)
	refresh_unlocks()


## Shows the lift and compactor only once they are bought (also after loading).
func refresh_unlocks() -> void:
	_crane.visible = _service.has_lift()
	_bucket.visible = _service.has_lift()
	_bucket.get_child(0).set_deferred("disabled", not _service.has_lift())
	_compactor.visible = _service.has_compactor() and _service.compactor_placed


## Where the bucket rests (world height of the ice below the rope).
func set_bucket_floor(world_y: float) -> void:
	_bucket_floor_y = world_y
	if _service.bucket_phase == MachineService.Phase.BOTTOM:
		_place_bucket(world_y)


func _on_ladders_changed(list: Array[Dictionary]) -> void:
	for child: Node in _ladders.get_children():
		_ladders.remove_child(child)
		child.queue_free()
	for i: int in list.size():
		var entry: Dictionary = list[i]
		var foot: Vector3 = entry["pos"]
		var yaw: float = entry["yaw"]
		var height: float = entry["height"]
		var ladder: Ladder = Ladder.new()
		_ladders.add_child(ladder)
		ladder.setup(i, foot, yaw, height, _service.config.ladder_offset,
				_service.config.ladder_top_extra, wood_material)
		ladder.take_down_requested.connect(_service.request_remove_ladder)


func _on_bucket_changed(litres: float, phase: int, seconds: float) -> void:
	if _bucket_tween != null:
		_bucket_tween.kill()
	var top: float = _crane_top.y - 0.8
	if phase == MachineService.Phase.BOTTOM:
		_place_bucket(_bucket_floor_y)
		_bucket.prompt = "Press E to load your ice into the bucket (up to %s)" % IceWeight.text(_service.bucket_capacity())
		return
	_bucket.prompt = "Bucket on its way %s (%s)" % ["up" if phase == MachineService.Phase.UP else "down", IceWeight.text(litres)]
	var from: float = _bucket_floor_y if phase == MachineService.Phase.UP else top
	var to: float = top if phase == MachineService.Phase.UP else _bucket_floor_y
	_place_bucket(from)
	_bucket_tween = create_tween()
	_bucket_tween.tween_method(_place_bucket, from, to, maxf(seconds, 0.05))


func _on_compactor_changed(placed: bool, pos: Vector3, yaw: float) -> void:
	_compactor.global_position = pos
	_compactor.rotation.y = yaw
	_compactor.visible = placed and _service.has_compactor()


func _place_bucket(world_y: float) -> void:
	_bucket.global_position = Vector3(_crane_top.x, world_y + BUCKET_SIZE.y * 0.5, _crane_top.z)
	var length: float = maxf(0.05, _crane_top.y - (world_y + BUCKET_SIZE.y))
	(_rope.mesh as CylinderMesh).height = length
	_rope.global_position = Vector3(_crane_top.x, _crane_top.y - length * 0.5, _crane_top.z)


func _build_crane(lift_world: Vector3) -> void:
	add_child(_crane)
	_crane.name = "BucketLift"
	_crane_top = lift_world + Vector3.UP * CRANE_HEIGHT
	var mast_at: Vector3 = lift_world + Vector3(-1.4, 0.0, 0.0)
	_box(_crane, Vector3(0.18, CRANE_HEIGHT, 0.18), mast_at + Vector3.UP * CRANE_HEIGHT * 0.5, metal_material)
	_box(_crane, Vector3(1.8, 0.14, 0.14), Vector3(lift_world.x - 0.6, _crane_top.y, lift_world.z), metal_material)
	SignTag.make(_crane, mast_at + Vector3(0.0, CRANE_HEIGHT + 0.5, 0.0), "BUCKET LIFT\nload ice at the bottom",
			UiStyle.config().ice_blue).always_show = true
	var rope: CylinderMesh = CylinderMesh.new()
	rope.top_radius = 0.015
	rope.bottom_radius = 0.015
	_rope.mesh = rope
	_rope.material_override = metal_material
	_crane.add_child(_rope)
	_bucket.name = "Bucket"
	_bucket.prompt = "Press E to load your ice into the bucket"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = BUCKET_SIZE
	shape.shape = box
	_bucket.add_child(shape)
	_box(_bucket, BUCKET_SIZE, Vector3.ZERO, wood_material, true)
	add_child(_bucket)
	_place_bucket(lift_world.y)


func _build_compactor() -> void:
	_compactor.name = "IceCompactor"
	_compactor.prompt = "Press E to compact the ice in your pack"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.8, 0.9, 0.8)
	shape.shape = box
	_compactor.add_child(shape)
	shape.position.y = 0.45
	add_compactor_model(_compactor, machine_material, metal_material)
	add_child(_compactor)
	_compactor.visible = false


## Adds the compactor's look to `parent`, standing on its origin (also its blueprint).
static func add_compactor_model(parent: Node3D, body: Material, metal: Material) -> void:
	ShapeKit.box(parent, Vector3(0.8, 0.9, 0.8), body, Vector3(0.0, 0.45, 0.0))
	ShapeKit.box(parent, Vector3(0.6, 0.12, 0.6), metal, Vector3(0.0, 0.95, 0.0))


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material, local: bool = false) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	parent.add_child(view)
	if local:
		view.position = at
	else:
		view.global_position = at
