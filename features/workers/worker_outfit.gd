class_name WorkerOutfit
## The clothes worker bears wear: a hard hat and vest in one of a few colours
## (placeholder for the 3 to 4 real outfits in docs/ASSET_PLAN.md), and the
## bear artist's beret and smock. Looks only. Must NOT change game state.

const COLORS: Array[Color] = [Color(1.0, 0.55, 0.1), Color(0.95, 0.85, 0.15), Color(0.2, 0.5, 0.95), Color(0.25, 0.75, 0.35)]


## Puts work clothes number `outfit` on `bear`; returns the parts.
static func crew(bear: PolarBear, outfit: int) -> Array[MeshInstance3D]:
	var color: StandardMaterial3D = AutomationModels.material("robot").duplicate() as StandardMaterial3D
	color.albedo_color = COLORS[outfit % COLORS.size()]
	var hat_mesh: CylinderMesh = CylinderMesh.new()
	hat_mesh.top_radius = 0.2
	hat_mesh.bottom_radius = 0.3
	hat_mesh.height = 0.16
	var hat: MeshInstance3D = ShapeKit.add(bear.body(), hat_mesh, color, Vector3(0.0, 1.66, 0.02))
	var vest: MeshInstance3D = ShapeKit.box(bear.body(), Vector3(0.62, 0.42, 0.5), color, Vector3(0.0, 0.95, 0.03))
	return [hat, vest]


## Puts the artist's beret, paint-spotted smock and chisel on `bear`; returns the parts.
static func artist(bear: PolarBear) -> Array[MeshInstance3D]:
	var red: StandardMaterial3D = ShapeKit.mat(Color(0.75, 0.15, 0.2), 0.9)
	var beret: MeshInstance3D = ShapeKit.sphere(bear.body(), Vector3(0.58, 0.16, 0.54), red, Vector3(0.07, 1.67, 0.0))
	beret.rotation.z = -0.25
	var parts: Array[MeshInstance3D] = [beret, ShapeKit.sphere(bear.body(), Vector3.ONE * 0.07, red, Vector3(0.09, 1.77, 0.0)),
		ShapeKit.box(bear.body(), Vector3(0.66, 0.6, 0.56), ShapeKit.mat(Color(0.93, 0.9, 0.82), 0.95), Vector3(0.0, 0.85, 0.03)),
		ShapeKit.stick(bear.arm(), Vector3(0.0, -0.5, -0.12), Vector3(0.0, -0.5, 0.26), 0.03, AutomationModels.material("metal"))]
	var paints: Array[Color] = [Color(0.2, 0.6, 0.95), Color(0.95, 0.6, 0.2), Color(0.35, 0.75, 0.4)]
	for i: int in paints.size():
		parts.append(ShapeKit.sphere(bear.body(), Vector3(0.1, 0.1, 0.03), ShapeKit.mat(paints[i]), Vector3(-0.17 + i * 0.16, 0.75 + (i % 2) * 0.18, 0.315)))
	return parts
