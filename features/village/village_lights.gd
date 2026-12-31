class_name VillageLights
extends Node3D
## The warm things of a building in Bearville: lanterns by its door that come
## on after dark, smoke from its chimneys, and the fire in the fire pit.
## Shown once the building is finished. Cosmetic. Must NOT change game state.

const WARM: Color = Color(1.0, 0.62, 0.28)
const IRON: Color = Color(0.07, 0.07, 0.08)
const FLAME: Shader = preload("res://features/village/look/flame.gdshader")
const ICE_PICTURE: Texture2D = preload("res://assets/village/surfaces/ice.png")
## Lanterns light the snow around them this far (m), and only while you are
## this near (m), because many small lights add up.
const REACH: float = 5.0
const SEE_LIGHT: float = 45.0
const LANTERN_ENERGY: float = 1.5
const FIRE_ENERGY: float = 3.2

static var _smoke_look: ParticleProcessMaterial = null
static var _smoke_puff: QuadMesh = null

var _lamps: Array[OmniLight3D] = []
var _glass: StandardMaterial3D = null
var _fire: OmniLight3D = null
var _time: float = 0.0


## Adds a lantern at each of `lamps` and smoke over each of `chimneys`.
func build(lamps: Array[Vector3], chimneys: Array[Vector3]) -> void:
	set_process(false)
	if not lamps.is_empty():
		_glass = ShapeKit.mat(WARM, 0.3, 0.3)
	for i: int in lamps.size():
		_add_lantern(lamps[i], i == 0 or lamps.size() == 2 and lamps[0].distance_to(lamps[1]) > 2.0)
	for at: Vector3 in chimneys:
		_add_smoke(at)


## Adds the burning fire of the fire pit.
func add_fire() -> void:
	set_process(true)
	for size: Vector3 in [Vector3(1.05, 1.35, 1.0), Vector3(0.65, 0.9, 1.0)]:
		var card: QuadMesh = QuadMesh.new()
		var look: ShaderMaterial = ShaderMaterial.new()
		look.shader = FLAME
		look.set_shader_parameter(&"ice", ICE_PICTURE)
		var flame: MeshInstance3D = ShapeKit.add(self, card, look, Vector3(0.0, 0.12 + size.y * 0.5, 0.0))
		flame.scale = size
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ShapeKit.sphere(self, Vector3(0.85, 0.14, 0.85), ShapeKit.mat(Color(1.0, 0.25, 0.04), 0.9, 1.6), Vector3(0.0, 0.08, 0.0))
	_fire = _light(Vector3.UP * 0.95, 9.0, FIRE_ENERGY)
	_fire.light_color = Color(1.0, 0.55, 0.22)
	_add_smoke(Vector3.UP * 1.2)


## Turns the lanterns up for `darkness` (0 = day, 1 = night).
func show_time(darkness: float) -> void:
	if _glass != null:
		_glass.emission_energy_multiplier = lerpf(0.25, 3.5, darkness)
	for lamp: OmniLight3D in _lamps:
		lamp.visible = darkness > 0.05
		lamp.light_energy = LANTERN_ENERGY * darkness


func _process(delta: float) -> void:
	_time += delta
	_fire.light_energy = FIRE_ENERGY * (0.86 + 0.09 * sin(_time * 11.0) + 0.06 * sin(_time * 17.3 + 1.0) + 0.05 * sin(_time * 5.1))


func _add_lantern(at: Vector3, shines: bool) -> void:
	var iron: StandardMaterial3D = ShapeKit.mat(IRON, 0.5)
	ShapeKit.box(self, Vector3(0.1, 0.16, 0.1), _glass, at)
	ShapeKit.box(self, Vector3(0.14, 0.03, 0.14), iron, at + Vector3.DOWN * 0.09)
	ShapeKit.cylinder(self, 0.02, 0.1, 0.07, iron, at + Vector3.UP * 0.11)
	ShapeKit.box(self, Vector3(0.015, 0.12, 0.015), iron, at + Vector3.UP * 0.18)
	for part: Node in get_children().slice(-4):
		(part as GeometryInstance3D).visibility_range_end = SEE_LIGHT * (3.0 if part == get_child(-4) else 0.7)
		(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shines:
		var lamp: OmniLight3D = _light(at + Vector3(0.0, 0.05, 0.15), REACH, 0.0)
		lamp.visible = false
		_lamps.append(lamp)


func _light(at: Vector3, reach: float, energy: float) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = WARM
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	light.distance_fade_enabled = true
	light.distance_fade_begin = SEE_LIGHT
	light.distance_fade_length = 15.0
	add_child(light)
	return light


func _add_smoke(at: Vector3) -> void:
	var smoke: GPUParticles3D = GPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.amount = 14
	smoke.lifetime = 6.0
	smoke.preprocess = 6.0
	smoke.randomness = 0.4
	smoke.process_material = _smoke()
	smoke.draw_pass_1 = _smoke_puff
	smoke.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(5.0, 5.5, 4.0))
	smoke.visibility_range_end = 90.0
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position = at
	add_child(smoke)


# How smoke moves and looks, shared by every chimney.
static func _smoke() -> ParticleProcessMaterial:
	if _smoke_look != null:
		return _smoke_look
	_smoke_look = ParticleProcessMaterial.new()
	_smoke_look.direction = Vector3.UP
	_smoke_look.spread = 9.0
	_smoke_look.initial_velocity_min = 0.35
	_smoke_look.initial_velocity_max = 0.6
	_smoke_look.gravity = Vector3(0.09, 0.05, 0.03)  # it drifts with the wind
	_smoke_look.angle_max = 360.0
	_smoke_look.scale_min = 0.5
	_smoke_look.scale_max = 0.8
	var grow: Curve = Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	var bigger: CurveTexture = CurveTexture.new()
	bigger.curve = grow
	_smoke_look.scale_curve = bigger
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
	var ramp: GradientTexture1D = GradientTexture1D.new()
	ramp.gradient = fade
	_smoke_look.color_ramp = ramp
	var soft: Gradient = Gradient.new()
	soft.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	soft.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)])
	var puff: GradientTexture2D = GradientTexture2D.new()
	puff.gradient = soft
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.72, 0.74, 0.79)
	look.albedo_texture = puff
	look.vertex_color_use_as_albedo = true
	look.roughness = 1.0
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	_smoke_puff = QuadMesh.new()
	_smoke_puff.material = look
	return _smoke_look
