class_name SpecimenSurface
## Purely cosmetic: gives every part of a find's placeholder model a bumpy,
## mottled surface (triplanar noise) instead of flat plastic colours. Works on
## any primitive-built model, so new finds get it for free. Real models with
## their own textures are left alone. Must NOT affect shape or gameplay.

const LOOK_PATH: String = "res://data/specimen_look.tres"


## Applies the look to every MeshInstance3D under `root` that uses a plain
## StandardMaterial3D without its own normal map.
static func apply(root: Node) -> void:
	var look: SpecimenLook = load(LOOK_PATH) as SpecimenLook
	if look == null:
		return
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		for s: int in mi.get_surface_override_material_count():
			var base: StandardMaterial3D = mi.get_surface_override_material(s) as StandardMaterial3D
			if base == null or base.normal_enabled or base.albedo_texture != null:
				continue
			mi.set_surface_override_material(s, _detailed(base, look))


static func _detailed(base: StandardMaterial3D, look: SpecimenLook) -> StandardMaterial3D:
	var m: StandardMaterial3D = base.duplicate() as StandardMaterial3D
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * look.detail_scale
	m.normal_enabled = true
	m.normal_texture = look.normal_texture
	m.normal_scale = look.normal_strength
	if look.mottle_texture != null:
		m.detail_enabled = true
		m.detail_mask = null
		m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		m.detail_albedo = look.mottle_texture
		m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	return m
