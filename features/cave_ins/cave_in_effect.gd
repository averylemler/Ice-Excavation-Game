class_name CaveInEffect
extends Node3D
## What one cave-in looks and sounds like: cracks spreading over the roof and
## walls, bits of ice raining down faster and faster, creaks; then the roof
## comes down as blocks that pile up around the spot (CaveInBlocks). Cosmetic,
## on every PC. Made by CaveInView. Must NOT change game state.

## Seconds the blocks stay after the rubble ice is there (its mesh takes a moment).
const LINGER: float = 0.5

var _config: CaveInConfig = null
var _terrain: PitTerrain = null
var _spot: Vector3 = Vector3.ZERO
var _roof: float = 2.6
var _age: float = 0.0
var _next_creak: float = 0.0
var _falling: bool = false
var _cracks: Array[PackedVector3Array] = []
var _crack_mesh: ImmediateMesh = ImmediateMesh.new()
var _crack_steps: int = 0
var _bits: Array[CPUParticles3D] = []
var _blocks: CaveInBlocks = null


## Starts the warning over `spot` (world, at the floor).
func start(terrain: PitTerrain, config: CaveInConfig, spot: Vector3) -> void:
	_config = config
	_terrain = terrain
	_spot = spot
	var roof: float = CaveInRoof.height(terrain, spot, config.roof_height)
	if roof > 0.0:
		_roof = roof
	_cracks = CaveInRoof.cracks(terrain, spot, config.roof_height, config.crack_count)
	var drawn: MeshInstance3D = MeshInstance3D.new()
	drawn.name = "Cracks"
	drawn.mesh = _crack_mesh
	var look: StandardMaterial3D = ShapeKit.mat(config.crack_color, 0.4, 0.25)
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	drawn.material_override = look
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drawn)
	_bits.append(_rain(26, 0.03))


## How far the warning is (0 = first creak, 1 = the roof goes).
func progress() -> float:
	return clampf(_age / maxf(_config.warning_seconds, 0.01), 0.0, 1.0)


## How hard the ground shakes here now (m of camera movement).
func shake() -> float:
	return _config.fall_shake if _falling else _config.warning_shake * progress()


## Where it happens (world).
func spot() -> Vector3:
	return _spot


## The roof comes down.
func fall() -> void:
	_falling = true
	_age = _config.warning_seconds
	_play(CaveInSounds.rumble(), 4.0, 1.0)
	_blocks = CaveInBlocks.new()
	add_child(_blocks)
	_blocks.drop(_terrain, _config, _spot, _roof)
	get_node("Cracks").queue_free()  # the cracked ice is what falls
	_bits.append(_rain(80, 0.06))


## The rubble ice is there: the blocks give way to it, then this is gone.
func finish() -> void:
	_stop_rain()
	set_process(false)
	get_tree().create_timer(LINGER).timeout.connect(func() -> void:
		for child: Node in get_children():
			if child is GeometryInstance3D or child is CaveInBlocks:
				(child as Node3D).visible = false)
	get_tree().create_timer(3.0).timeout.connect(queue_free)


## The roof holds: the rain of ice stops and the cracks freeze over.
func settle() -> void:
	_stop_rain()
	set_process(false)
	var look: StandardMaterial3D = (get_node("Cracks") as MeshInstance3D).material_override as StandardMaterial3D
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var fade: Tween = create_tween()
	fade.tween_property(look, "albedo_color:a", 0.0, 3.0)
	fade.tween_callback(queue_free)


## Points drawn in the cracks so far (tests).
func crack_steps() -> int:
	return _crack_steps


func _process(delta: float) -> void:
	_age += delta
	if _falling:
		return
	_grow_cracks()
	var urgent: bool = progress() >= 1.0 - _config.urgent_share
	if urgent and _bits.size() < 2:
		_bits.append(_rain(34, 0.055))
	_next_creak -= delta
	if _next_creak <= 0.0:
		_next_creak = lerpf(_config.creak_seconds.x, _config.creak_seconds.y, progress()) * randf_range(0.8, 1.2)
		_play(CaveInSounds.creak(), lerpf(-6.0, 3.0, progress()), randf_range(0.75, 1.2))


# Draws the cracks up to where they have spread by now: ribbons that lie on
# the ice, thinner toward the tip.
func _grow_cracks() -> void:
	var longest: int = 0
	for line: PackedVector3Array in _cracks:
		longest = maxi(longest, line.size())
	var steps: int = mini(longest, 2 + int(progress() * longest))
	if steps == _crack_steps or longest == 0:
		return
	_crack_steps = steps
	_crack_mesh.clear_surfaces()
	_crack_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for line: PackedVector3Array in _cracks:
		for i: int in mini(steps, line.size()) - 1:
			var along: Vector3 = line[i + 1] - line[i]
			var out: Vector3 = (line[i] - (_spot + Vector3.UP * 1.2)).normalized()
			var side: Vector3 = along.cross(out).normalized() * _config.crack_width * 0.5
			var a: Vector3 = side * (1.0 - float(i) / line.size())
			var b: Vector3 = side * (1.0 - float(i + 1) / line.size())
			for p: Vector3 in [line[i] - a, line[i] + a, line[i + 1] + b, line[i] - a, line[i + 1] + b, line[i + 1] - b]:
				_crack_mesh.surface_set_normal(-out)
				_crack_mesh.surface_add_vertex(p)
	_crack_mesh.surface_end()


# Bits of ice dropping off the roof.
func _rain(amount: int, size: float) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING  # around the spot, not into the player's eyes
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_height = 0.05
	p.emission_ring_radius = 1.2
	p.emission_ring_inner_radius = 0.45
	p.direction = Vector3.DOWN
	p.initial_velocity_max = 0.6
	p.gravity = Vector3.DOWN * 9.8
	p.scale_amount_min = 0.4
	p.angular_velocity_max = 300.0
	var bit: ArrayMesh = CaveInBlocks.lump(RandomNumberGenerator.new(), size)
	bit.surface_set_material(0, ShapeKit.mat(CaveInBlocks.ice_color(_spot), 0.3))
	p.mesh = bit
	add_child(p)
	p.global_position = _spot + Vector3.UP * (_roof - 0.1)
	return p


func _stop_rain() -> void:
	for p: CPUParticles3D in _bits:
		p.emitting = false


func _play(stream: AudioStream, volume_db: float, pitch: float) -> void:
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.volume_db = volume_db
	sound.pitch_scale = pitch
	add_child(sound)
	sound.global_position = _spot + Vector3.UP * _roof
	sound.finished.connect(sound.queue_free)
	sound.play()
