class_name IceDebris
extends Node3D
## Cosmetic feedback for every carve on every PC: a burst of flying ice chips
## and a crunchy hit sound at the chip (heat tools: a puff of steam and a soft hiss). Not networked, no gameplay effect.
## Must be a child of the IceTerrain (uses its local space).

@export var ice: IceService

const MAX_PARTICLES: int = 40
const SOUND_SECONDS: float = 0.18
const SAMPLE_RATE: int = 22050

static var _crunch: AudioStreamWAV = null
static var _chip_material: StandardMaterial3D = null
static var _hiss: AudioStreamWAV = null
static var _steam_material: StandardMaterial3D = null


func _ready() -> void:
	ice.carve_applied.connect(_on_carve_applied)
	if _crunch == null:
		_crunch = _make_crunch()
	if _hiss == null:
		_hiss = _make_crunch(1.0, 7)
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
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	sound.stream = _hiss if op.melt else _crunch
	sound.pitch_scale = clampf(0.09 / op.radius, 0.6, 1.6) * randf_range(0.9, 1.1)
	sound.volume_db = (-6.0 if litres > 0.0 else -14.0) - (10.0 if op.melt else 0.0)
	add_child(sound)
	sound.global_position = world_pos
	sound.finished.connect(sound.queue_free)
	sound.play()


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


## Builds a short noisy "crunch" sound in code (placeholder until real audio).
## follow 0.35 = a low crunch; 1.0 = raw white noise, a soft hiss.
static func _make_crunch(follow: float = 0.35, rng_seed: int = 42) -> AudioStreamWAV:
	var frames: int = int(SAMPLE_RATE * SOUND_SECONDS)
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed
	var low: float = 0.0
	for i: int in frames:
		var t: float = float(i) / frames
		var env: float = pow(1.0 - t, 3.0) * (0.6 + 0.4 * float(rng.randf() < 0.3))
		low = lerpf(low, rng.randf_range(-1.0, 1.0), follow)
		var s: int = int(clampf(low * env * 1.6, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, s)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav
