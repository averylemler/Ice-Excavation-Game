class_name EnvironmentMaterials
extends RefCounted
## Surfaces of the five environments. Kit pieces (buildings, signs, props)
## name their surfaces ICE, ROOF, TIMBER and so on; `dress()` gives each one
## this environment's colours, so one shape serves every city.
## Must NOT change meshes or game state.

const GROUND: Shader = preload("res://features/environments/ground.gdshader")
const DIR: String = "res://assets/environments/textures/"
## Slots that look the same everywhere: texture, normal, roughness, metallic, tint.
const SHARED: Dictionary = {
	"TIMBER": ["timber", "timber_n", 0.8, 0.0, Color.WHITE],
	"BARK": ["bark", "bark_n", 0.95, 0.0, Color.WHITE],
	"GOLD": ["gold", "metal_n", 0.3, 0.9, Color.WHITE],
	"IRON": ["iron", "metal_n", 0.5, 0.7, Color.WHITE],
	"ROCK": ["iron", "bark_n", 0.9, 0.0, Color(0.75, 0.62, 0.62)],
	"PAPER": ["cloth", "cloth_n", 0.95, 0.0, Color(0.96, 0.86, 0.66)],
	"CLOTHW": ["cloth", "cloth_n", 0.7, 0.0, Color(1.0, 0.97, 0.97)],
	"MOSS": ["cloth", "bark_n", 1.0, 0.0, Color(0.36, 0.5, 0.2)],
	"LEAF": ["cloth", "bark_n", 0.9, 0.0, Color(0.42, 0.58, 0.32)],
	"BLOSSOM": ["cloth", "bark_n", 0.85, 0.0, Color(1.0, 0.66, 0.79)],
}

## Slots that look different in a city nobody lives in.
const DARK: Array[String] = ["GLOW", "FLAME", "CLOTH", "FOLIAGE"]

static var _made: Dictionary[String, StandardMaterial3D] = {}
static var _grounds: Dictionary[StringName, ShaderMaterial] = {}


## Gives every named surface under `root` the look's colours. `lit` = false
## gives the abandoned look: dark windows, no fires, faded cloth.
static func dress(root: Node, look: EnvironmentLook, lit: bool = true) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = node as MeshInstance3D
		for i: int in view.mesh.get_surface_count():
			var from: Material = view.mesh.surface_get_material(i)
			if from == null:
				continue
			var slot: String = from.resource_name.get_slice(".", 0)
			var made: StandardMaterial3D = surface(slot, look) if lit or not DARK.has(slot) else dark(slot, look)
			if made != null:
				view.set_surface_override_material(i, made)


## The material for one surface name, or null when the name is not a kit slot.
static func surface(slot: String, look: EnvironmentLook) -> StandardMaterial3D:
	var key: String = "%s/%s" % [look.id, slot]
	if _made.has(key):
		return _made[key]
	var mat: StandardMaterial3D = _make(slot, look)
	if mat != null:
		_made[key] = mat
	return mat


## The abandoned version of one of the DARK slots.
static func dark(slot: String, look: EnvironmentLook) -> StandardMaterial3D:
	var key: String = "%s/%s/dark" % [look.id, slot]
	if _made.has(key):
		return _made[key]
	var mat: StandardMaterial3D = surface(slot, look).duplicate() as StandardMaterial3D
	match slot:
		"GLOW":  # frosted glass with no light behind it
			mat.emission_enabled = false
			mat.albedo_color = look.cave_fog.darkened(0.35).lerp(look.layer_colors[3], 0.12)
			mat.roughness = 0.16
			mat.metallic_specular = 0.7
		"FLAME":
			mat.albedo_texture = null
			mat.albedo_color = Color(0, 0, 0, 0)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		"CLOTH":
			mat.albedo_color = look.cloth_color.lerp(look.layer_colors[4], 0.45).darkened(0.25)
		"FOLIAGE":
			mat.albedo_color = Color(0.62, 0.78, 0.74)
	_made[key] = mat
	return mat


## The snow, sand, ash or petals this environment stands on. UVs in metres / 4.
static func ground(look: EnvironmentLook) -> ShaderMaterial:
	if _grounds.has(look.id):
		return _grounds[look.id]
	var tex: String = "ground_%s" % look.id
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = GROUND
	mat.set_shader_parameter("albedo_tex", load(DIR + tex + ".jpg"))
	mat.set_shader_parameter("normal_tex", load(DIR + tex + "_n.jpg"))
	if ResourceLoader.exists(DIR + tex + "_glow.jpg"):
		mat.set_shader_parameter("glow_tex", load(DIR + tex + "_glow.jpg"))
		mat.set_shader_parameter("glow_strength", 1.6)
	_grounds[look.id] = mat
	return mat


static func _make(slot: String, look: EnvironmentLook) -> StandardMaterial3D:
	if SHARED.has(slot):
		var row: Array = SHARED[slot]
		var plain: StandardMaterial3D = _textured(row[0] as String, row[1] as String, row[2] as float, row[3] as float)
		plain.albedo_color = row[4] as Color
		return plain
	var mat: StandardMaterial3D = null
	match slot:
		"ICE":
			mat = _textured("ice_brick_%s" % look.id, "ice_brick_n", 0.24, 0.0)
			mat.metallic_specular = 0.6
			mat.emission_enabled = true
			mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			mat.emission = Color(0.05, 0.05, 0.05)
			mat.emission_texture = mat.albedo_texture
		"SHARD":
			mat = StandardMaterial3D.new()
			mat.albedo_color = look.layer_colors[2]
			mat.roughness = 0.08
			mat.metallic_specular = 0.8
			mat.normal_enabled = true
			mat.normal_texture = load(DIR + "ice_cave_n.jpg") as Texture2D
			mat.normal_scale = 0.3
			mat.emission_enabled = true
			mat.emission = look.layer_colors[2]
			mat.emission_energy_multiplier = 0.22
			mat.rim_enabled = true
			mat.rim = 0.7
		"FLAME":
			mat = StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_texture = _flame_ramp()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"WATER":  # a canal frozen over
			mat = _textured("ice_cave_%s" % look.id, "ice_cave_n", 0.05, 0.0)
			mat.albedo_color = Color(1.25, 1.3, 1.35)
			mat.metallic_specular = 0.9
			mat.normal_scale = 0.3
		"LAVA":
			mat = _textured("lava", "lava_n", 0.8, 0.0)
			mat.emission_enabled = true
			mat.emission_texture = load(DIR + "lava_glow.jpg") as Texture2D
			mat.emission_energy_multiplier = 0.7
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"EARTH":
			mat = _textured("ground_%s" % look.id, "ground_%s_n" % look.id, 0.95, 0.0)
		"FOLIAGE":
			mat = StandardMaterial3D.new()
			mat.albedo_texture = load(DIR + "leaves.png") as Texture2D
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold = 0.4
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.roughness = 0.85
			mat.backlight_enabled = true
			mat.backlight = Color(0.2, 0.32, 0.16)
		"DEEP", "PALE":  # the same cut ice from deeper down, or from the top
			mat = surface("ICE", look).duplicate() as StandardMaterial3D
			mat.albedo_color = Color(0.6, 0.6, 0.64) if slot == "DEEP" else Color(1.5, 1.45, 1.45)
			mat.emission_enabled = slot == "PALE"
		"CAVE":
			mat = _textured("ice_cave_%s" % look.id, "ice_cave_n", 0.3, 0.0)
			mat.uv1_scale = Vector3.ONE * 0.45
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"ROOF":
			mat = _textured("roof_%s" % look.id, "roof_n", 0.6, 0.0)
		"PAVE":
			mat = _textured("paving_%s" % look.id, "paving_n", 0.7, 0.0)
		"SNOW":
			mat = StandardMaterial3D.new()
			mat.albedo_color = Color.WHITE.lerp(look.layer_colors[0], 0.6)
			mat.roughness = 0.9
		"CLOTH":
			mat = _textured("cloth", "cloth_n", 0.9, 0.0)
			mat.albedo_color = look.cloth_color
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"GLOW":
			mat = StandardMaterial3D.new()
			mat.albedo_color = look.window_color
			mat.emission_enabled = true
			mat.emission = look.window_color
			mat.emission_energy_multiplier = 1.8
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"CLEAR":
			mat = StandardMaterial3D.new()
			mat.albedo_color = Color(look.layer_colors[1], 0.3)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.06
			mat.metallic_specular = 0.9
			mat.rim_enabled = true
			mat.rim = 0.8
			mat.normal_enabled = true
			mat.normal_texture = load(DIR + "ice_cave_n.jpg") as Texture2D
			mat.normal_scale = 0.35
	return mat


# Pale at the foot of a flame, deep orange and see-through at its tip.
static func _flame_ramp() -> GradientTexture2D:
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	ramp.colors = PackedColorArray([Color(0.95, 0.2, 0.03, 0.15), Color(1.0, 0.36, 0.06, 0.8), Color(1.0, 0.68, 0.2, 0.95), Color(1.0, 0.92, 0.62, 1.0)])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = ramp
	tex.width = 4
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(0.0, 1.0)
	return tex


static func _textured(albedo: String, normal: String, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = load(DIR + albedo + ".jpg") as Texture2D
	mat.normal_enabled = true
	mat.normal_texture = load(DIR + normal + ".jpg") as Texture2D
	mat.roughness = roughness
	mat.metallic = metallic
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat
