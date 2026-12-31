class_name EnvironmentSet
extends Node3D
## Builds one set of an environment (its land, its town's extras or its lost
## city) from an EnvironmentLayout and dresses it in the environment's colours.
## Looks only: no collision, no game state. The game does not use these sets
## yet; tools/environment_shots.gd shows them.

const ART: String = "res://assets/environments/"
const VILLAGE: String = "village/"
const GROUND_REACH: float = 700.0


## Puts every piece of `layout` in place, leaving out pieces nearer the middle
## than `clear_radius` metres (so a town can stand inside its landscape).
func build(layout: EnvironmentLayout, look: EnvironmentLook, clear_radius: float = 0.0) -> void:
	for i: int in layout.pieces.size():
		var spot: Vector3 = layout.at[i].origin
		if clear_radius > 0.0 and Vector2(spot.x, spot.z).length() < clear_radius:
			continue
		var piece: Node3D = make_piece(layout.pieces[i], look)
		if piece != null:
			add_child(piece)
			piece.transform = layout.at[i]


## One piece on its own, or null (with a warning) when its file is missing.
static func make_piece(piece: String, look: EnvironmentLook) -> Node3D:
	if piece.begins_with(VILLAGE):
		return _town_building(piece.trim_prefix(VILLAGE), look)
	if piece == "lost_bear":
		return look.lost_bear.instantiate() as Node3D
	var path: String = ART + piece + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("EnvironmentSet: no model at %s" % path)
		return null
	var made: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	EnvironmentMaterials.dress(made, look)
	return made


## Flat ground with a round hole of `hole` metres, for the land set.
func add_ground(look: EnvironmentLook, hole: float) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: PackedFloat32Array = PackedFloat32Array([hole, hole + 30.0, 140.0, GROUND_REACH])
	for r: int in rings.size() - 1:
		for i: int in 96:
			var a: Vector2 = Vector2.from_angle(TAU * i / 96.0)
			var b: Vector2 = Vector2.from_angle(TAU * (i + 1) / 96.0)
			for p: Vector2 in [a * rings[r], a * rings[r + 1], b * rings[r + 1], a * rings[r], b * rings[r + 1], b * rings[r]]:
				st.set_uv(p * 0.25)
				st.add_vertex(Vector3(p.x, 0.0, p.y))
	st.generate_normals()
	st.generate_tangents()
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = st.commit()
	view.material_override = EnvironmentMaterials.ground(look)
	add_child(view)


# A Bearville building in this environment's ice, from the village's own shapes.
static func _town_building(kind: String, look: EnvironmentLook) -> Node3D:
	var blocks: Array[Transform3D] = VillageBuildings.blocks(StringName(kind))
	var cube: BoxMesh = BoxMesh.new()
	var mat: StandardMaterial3D = EnvironmentMaterials.surface("ICE", look).duplicate() as StandardMaterial3D
	mat.vertex_color_use_as_albedo = true
	mat.uv1_scale = Vector3.ONE * 0.3
	mat.albedo_texture = load(EnvironmentMaterials.DIR + "cloth.jpg") as Texture2D
	mat.normal_enabled = false
	cube.material = mat
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = cube
	many.instance_count = blocks.size()
	for i: int in blocks.size():
		many.set_instance_transform(i, blocks[i])
		many.set_instance_color(i, look.layer_colors[1 + (i * 7 + i / 5) % 3])
	var view: MultiMeshInstance3D = MultiMeshInstance3D.new()
	view.multimesh = many
	return view
