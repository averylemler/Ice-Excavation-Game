class_name IceDebris
extends Node3D
## Cosmetic feedback for every carve on every PC: a burst of flying ice chips
## (heat tools: a puff of steam). Not networked, no gameplay effect.
## The sound of the hit is DigSounds (features/audio).
## Must be a child of the IceTerrain (uses its local space).

@export var ice: IceService

const MAX_PARTICLES: int = 40

static var _chip_material: StandardMaterial3D = null
static var _steam_material: StandardMaterial3D = null


func _ready() -> void:
	ice.carve_applied.connect(_on_carve_applied)
	if _steam_material == null:
		_steam_material = StandardMaterial3D.new()
		_steam_material.albedo_color = Color(1.0, 1.0, 1.0, 0.35)
		_steam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_steam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_steam_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	if _chip_material == null:
		_chip_material = StandardMaterial3D.new()
		_chip_material.albedo_color = Color(0.85, 0.93, 1.0, 0.85)
		_chip_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_chip_material.roughness = 0.2


func _on_carve_applied(op: CarveOp, result: IceCarveResult, _by_peer: int) -> void:
	var litres: float = result.total_litres()
	var world_pos: Vector3 = (get_parent() as Node3D).to_global(op.entry_point())
	if op.melt:
		_steam(world_pos, op.radius)
	else:
		_burst(world_pos, op.radius, litres)


func _burst(at: Vector3, radius: float, litres: float) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	var chip: BoxMesh = BoxMesh.new()
	chip.size = Vector3.ONE * radius * 0.18
	chip.material = _chip_material
	p.mesh = chip
	p.one_shot = true
	p.emitting = false
	p.amount = clampi(int(6 + litres * 12.0), 6, MAX_PARTICLES)
	p.lifetime = 0.8
	p.explosiveness = 0.95
	p.spread = 70.0
	p.direction = Vector3.UP
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.8
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.emitting = true


func _steam(at: Vector3, radius: float) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	var puff: QuadMesh = QuadMesh.new()
	puff.size = Vector2.ONE * radius * 0.8
	puff.material = _steam_material
	p.mesh = puff
	p.one_shot = true
	p.emitting = false
	p.amount = 5
	p.lifetime = 0.9
	p.explosiveness = 0.6
	p.spread = 25.0
	p.direction = Vector3.UP
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0, 0.4, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.emitting = true
