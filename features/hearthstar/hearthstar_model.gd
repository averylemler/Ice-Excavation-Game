class_name HearthstarModel
## The Hearthstar's shapes, cut like a gem: a five-pointed star in five kite
## pieces, the frame they fit into, and the rays of the whole star. The same
## pieces can lie in the lost cities. The star's middle is the origin and it
## faces +z.
## Pure builder. No game logic.

const BRASS: Color = Color(0.85, 0.68, 0.3)
const RAYS: int = 20


## Piece `index`, in its place in the star (turned round the star's middle).
## `glow` = how strongly it shines.
static func piece(config: HearthstarConfig, index: int, glow: float) -> MeshInstance3D:
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = "Piece%d" % (index + 1)
	view.mesh = _kite(config)
	var color: Color = config.colors[index]
	var ice: StandardMaterial3D = StandardMaterial3D.new()
	ice.albedo_color = color
	ice.roughness = 0.08
	ice.metallic_specular = 0.9
	ice.rim_enabled = true
	ice.rim = 0.6
	ice.emission_enabled = true
	ice.emission = color
	ice.emission_energy_multiplier = glow
	view.material_override = ice
	view.rotation.z = -TAU * index / config.count()
	return view


## A piece on its own, upright with its middle at the origin (the lost cities).
static func loose_piece(config: HearthstarConfig, index: int, glow: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var view: MeshInstance3D = piece(config, index, glow)
	view.rotation.z = 0.0
	view.position.y = -config.radius * 0.5
	root.add_child(view)
	return root


## The brass frame: the star's outline and a spoke between every two pieces.
static func frame(parent: Node3D, config: HearthstarConfig) -> void:
	var brass: StandardMaterial3D = ShapeKit.mat(BRASS, 0.3)
	brass.metallic = 0.6
	var points: int = config.count()
	for i: int in points:
		var tip: Vector3 = _at(config.radius + 0.07, float(i) / points)
		for side: float in [-0.5, 0.5]:
			var notch: Vector3 = _at(config.notch_radius + 0.07, (i + side) / points)
			ShapeKit.stick(parent, tip, notch, 0.035, brass)
		ShapeKit.stick(parent, Vector3.ZERO, _at(config.notch_radius + 0.07, (i + 0.5) / points), 0.022, brass)
		ShapeKit.sphere(parent, Vector3.ONE * 0.13, brass, tip)


## Rays of light round the whole star: flat, see-through, fading outward.
static func rays(config: HearthstarConfig) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in RAYS:
		var long: float = config.radius * (2.1 if i % 2 == 0 else 1.55)
		var turn: float = float(i) / RAYS
		var near: PackedVector3Array = [_at(0.3, turn - 0.004), _at(0.3, turn + 0.004)]
		var far: PackedVector3Array = [_at(long, turn - 0.009), _at(long, turn + 0.009)]
		for corner: Vector4 in [_v(near[0], 1.0), _v(far[0], 0.0), _v(far[1], 0.0), _v(near[0], 1.0), _v(far[1], 0.0), _v(near[1], 1.0)]:
			st.set_color(Color(config.light_color, corner.w * 0.4))
			st.add_vertex(Vector3(corner.x, corner.y, corner.z))
	var light: StandardMaterial3D = StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.vertex_color_use_as_albedo = true
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = "Rays"
	view.mesh = st.commit()
	view.material_override = light
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view


# One kite, point up: four flat faces rising to a ridge on the front, and the
# same on the back.
static func _kite(config: HearthstarConfig) -> ArrayMesh:
	var half: float = 0.5 / config.count()
	var in_by: Vector3 = Vector3(0.0, config.gap, 0.0)
	var rim: PackedVector3Array = [in_by * 2.0, _at(config.notch_radius, half) + Vector3(-config.gap, 0.0, 0.0),
		_at(config.radius, 0.0), _at(config.notch_radius, -half) + Vector3(config.gap, 0.0, 0.0)]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [1.0, -1.0]:
		var ridge: Vector3 = Vector3(0.0, config.notch_radius * 0.8, config.depth * side)
		for i: int in 4:
			var a: Vector3 = rim[i]
			var b: Vector3 = rim[(i + 1) % 4]
			var out: Vector3 = (ridge - a).cross(b - a).normalized()  # the side Godot draws a, b, ridge from
			var turned: bool = out.z * side < 0.0
			st.set_normal(-out if turned else out)
			for p: Vector3 in ([a, ridge, b] if turned else [a, b, ridge]):
				st.add_vertex(p)
	return st.commit()


# A point `r` from the middle, `turn` (0..1) clockwise from the top.
static func _at(r: float, turn: float) -> Vector3:
	return Vector3(sin(TAU * turn) * r, cos(TAU * turn) * r, 0.0)


static func _v(p: Vector3, alpha: float) -> Vector4:
	return Vector4(p.x, p.y, p.z, alpha)
