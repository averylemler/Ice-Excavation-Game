class_name Rope
extends Node3D
## One rappel rope: a hook stake at the top, a rope hanging straight down, and
## a climb zone (Area3D on layer LADDER, meta "climb_speed") that players
## climb like a ladder but faster. Press E on the hook to pull the rope up.
## Built by RappelView from RappelService data.
## Must NOT change game state: it only emits pull_up_requested.

## The player pressed E on this rope's hook.
signal pull_up_requested(index: int)

## Meta key on the climb zone that PlayerController reads for the climb speed.
const CLIMB_SPEED_META: StringName = &"climb_speed"
const ZONE_WIDTH: float = 0.9

var index: int = 0


## Builds the rope: hook at `top` (world), hanging down to world height
## `bottom_y`; climb_speed in m/s; top_extra = zone height above the hook.
func setup(p_index: int, top: Vector3, bottom_y: float, climb_speed: float, top_extra: float,
		rope_mat: Material, metal_mat: Material) -> void:
	index = p_index
	name = "Rope%d" % index
	position = top
	var length: float = maxf(0.1, top.y - bottom_y)
	var cord: CylinderMesh = CylinderMesh.new()
	cord.top_radius = 0.02
	cord.bottom_radius = 0.02
	cord.height = length
	cord.radial_segments = 6
	_mesh(cord, Vector3(0.0, -length * 0.5, 0.0), rope_mat)
	var stake: BoxMesh = BoxMesh.new()
	stake.size = Vector3(0.06, 0.5, 0.06)
	_mesh(stake, Vector3(0.0, -0.05, 0.0), metal_mat)
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.05
	ring.outer_radius = 0.08
	var ring_view: MeshInstance3D = _mesh(ring, Vector3(0.0, 0.18, 0.0), metal_mat)
	ring_view.rotation.x = PI * 0.5
	var zone: Area3D = Area3D.new()
	zone.collision_layer = PhysicsLayers.LADDER
	zone.collision_mask = 0
	zone.monitoring = false
	zone.set_meta(CLIMB_SPEED_META, climb_speed)
	var zone_shape: CollisionShape3D = CollisionShape3D.new()
	var zone_box: BoxShape3D = BoxShape3D.new()
	zone_box.size = Vector3(ZONE_WIDTH, length + top_extra, ZONE_WIDTH)
	zone_shape.shape = zone_box
	zone_shape.position = Vector3(0.0, (top_extra - length) * 0.5, 0.0)
	zone.add_child(zone_shape)
	add_child(zone)
	var hook: Interactable = Interactable.new()
	hook.prompt = "Press E to pull the rope up"
	var hook_shape: CollisionShape3D = CollisionShape3D.new()
	var hook_box: BoxShape3D = BoxShape3D.new()
	hook_box.size = Vector3(0.25, 0.5, 0.25)
	hook_shape.shape = hook_box
	hook_shape.position = Vector3(0.0, 0.0, 0.0)
	hook.add_child(hook_shape)
	add_child(hook)
	hook.collision_layer = PhysicsLayers.INTERACTABLE  # not WORLD: don't block the climb
	hook.interacted.connect(func() -> void: pull_up_requested.emit(index))


func _mesh(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	view.position = at
	add_child(view)
	return view
