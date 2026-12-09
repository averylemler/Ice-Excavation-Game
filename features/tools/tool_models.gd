class_name ToolModels
## Builds the first-person placeholder model for each tool from primitive
## meshes. Every model is held at the origin with the working end up (+Y);
## ToolView tilts and animates it. Purely cosmetic. Swap a tool for a real
## model later by giving ToolView a scene instead (docs/ASSET_PLAN.md).

const WOOD: Color = Color(0.55, 0.37, 0.2)
const PALE_WOOD: Color = Color(0.86, 0.74, 0.52)
const STEEL: Color = Color(0.66, 0.68, 0.72)
const DARK: Color = Color(0.12, 0.11, 0.1)
const SAFETY_YELLOW: Color = Color(0.95, 0.72, 0.1)


## Returns a new node holding the model for `model_id` (the ice pick if unknown).
static func build(model_id: StringName) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Model_%s" % model_id
	match model_id:
		&"toothpick":
			_cyl(root, 0.004, 0.004, 0.13, _mat(PALE_WOOD, 0.8), Vector3(0, 0.05, 0))
			_cyl(root, 0.0, 0.004, 0.025, _mat(PALE_WOOD, 0.8), Vector3(0, 0.127, 0))
		&"spoon":
			_box(root, Vector3(0.016, 0.17, 0.006), _mat(STEEL, 0.25, 0.9), Vector3(0, 0.06, 0))
			_sphere(root, Vector3(0.045, 0.065, 0.02), _mat(STEEL, 0.2, 0.9), Vector3(0, 0.17, -0.006))
		&"chisel":
			_cyl(root, 0.017, 0.02, 0.12, _mat(WOOD, 0.7), Vector3(0, 0.0, 0))
			_cyl(root, 0.008, 0.008, 0.1, _mat(STEEL, 0.3, 0.9), Vector3(0, 0.11, 0))
			_box(root, Vector3(0.028, 0.05, 0.006), _mat(STEEL, 0.25, 0.9), Vector3(0, 0.18, 0))
		&"steel_pickaxe":
			_pick(root, 0.46, Vector3(0.045, 0.06, 0.06), 0.22, 0.2, _mat(Color(0.3, 0.32, 0.36), 0.35, 0.9))
		&"power_chisel":
			_power(root, SAFETY_YELLOW, 0.035, 0.18, _mat(STEEL, 0.3, 0.9), 0.012, 0.12, Color.BLACK)
		&"jackhammer":
			_power(root, Color(0.85, 0.2, 0.1), 0.05, 0.26, _mat(STEEL, 0.3, 0.9), 0.016, 0.2, Color.BLACK)
			_box(root, Vector3(0.3, 0.025, 0.025), _mat(DARK, 0.8), Vector3(0, 0.0, 0))
		&"thermal_drill":
			_power(root, Color(0.95, 0.45, 0.1), 0.045, 0.22, _mat(Color(0.4, 0.4, 0.42), 0.4, 0.8), 0.02, 0.14, Color(1.0, 0.35, 0.1))
		&"plasma_cutter":
			_power(root, Color(0.18, 0.2, 0.24), 0.04, 0.22, _mat(Color(0.5, 0.52, 0.56), 0.3, 0.9), 0.014, 0.1, Color(0.3, 0.9, 1.0))
		&"hair_dryer":
			_heater(root, Color(0.95, 0.55, 0.7), 0.04, 0.12, 0.024)
		&"heat_gun":
			_heater(root, Color(0.2, 0.45, 0.85), 0.045, 0.17, 0.03)
		&"hand_saw":
			_cyl(root, 0.018, 0.02, 0.11, _mat(WOOD, 0.7), Vector3(0, -0.02, 0))
			_box(root, Vector3(0.07, 0.3, 0.003), _mat(STEEL, 0.25, 0.9), Vector3(0.02, 0.19, 0))
		&"ice_auger":
			_power(root, Color(0.15, 0.55, 0.3), 0.04, 0.16, _mat(STEEL, 0.3, 0.9), 0.02, 0.32, Color.BLACK)
			_box(root, Vector3(0.26, 0.022, 0.022), _mat(DARK, 0.8), Vector3(0, 0.05, 0))
		&"chainsaw":
			_box(root, Vector3(0.09, 0.14, 0.08), _mat(Color(0.95, 0.5, 0.08), 0.5, 0.1), Vector3(0, 0.03, 0))
			_box(root, Vector3(0.05, 0.3, 0.012), _mat(STEEL, 0.3, 0.9), Vector3(0, 0.24, 0))
			_box(root, Vector3(0.058, 0.3, 0.006), _mat(DARK, 0.6, 0.5), Vector3(0, 0.24, 0))
		&"mining_laser":
			_power(root, Color(0.85, 0.87, 0.9), 0.045, 0.24, _mat(Color(0.2, 0.22, 0.26), 0.2, 0.9), 0.022, 0.08, Color(1.0, 0.15, 0.2))
		&"blowtorch":
			_heater(root, Color(0.75, 0.15, 0.12), 0.05, 0.12, 0.018)
		&"steam_lance":
			_heater(root, Color(0.55, 0.58, 0.62), 0.035, 0.32, 0.014)
		&"thermal_lance":
			_heater(root, Color(0.12, 0.12, 0.14), 0.05, 0.36, 0.026)
		_:
			_pick(root, 0.36, Vector3(0.04, 0.05, 0.05), 0.15, 0.09, _mat(STEEL, 0.3, 0.9))
	return root


## Wooden handle with a grip, a pointed spike forward and a flat adze back.
static func _pick(root: Node3D, handle: float, collar: Vector3, spike: float, adze: float, steel: StandardMaterial3D) -> void:
	_cyl(root, 0.013, 0.016, handle, _mat(WOOD, 0.7), Vector3(0, handle * 0.5 - 0.08, 0))
	_cyl(root, 0.019, 0.019, 0.12, _mat(DARK, 0.9), Vector3(0, -0.02, 0))
	var top: float = handle - 0.08
	_box(root, collar, steel, Vector3(0, top, 0))
	var s: MeshInstance3D = _cyl(root, 0.0, 0.016, spike, steel, Vector3(0, top, -spike * 0.66))
	s.rotation = Vector3(-PI * 0.5, 0, 0)
	var a: MeshInstance3D = _box(root, Vector3(0.035, 0.012, adze), steel, Vector3(0, top + 0.005, adze * 0.72))
	a.rotation = Vector3(0.15, 0, 0)


## Motor body with a handle and a glowing (or plain) bit on top.
static func _power(root: Node3D, body: Color, radius: float, length: float, bit_mat: StandardMaterial3D,
		bit_radius: float, bit_length: float, glow: Color) -> void:
	_cyl(root, 0.02, 0.02, 0.1, _mat(DARK, 0.9), Vector3(0, -0.04, 0))
	_cyl(root, radius, radius * 1.1, length, _mat(body, 0.5, 0.2), Vector3(0, length * 0.5 + 0.01, 0))
	_cyl(root, bit_radius * 0.4, bit_radius, bit_length, bit_mat, Vector3(0, length + bit_length * 0.5, 0))
	if glow != Color.BLACK:
		var tip: StandardMaterial3D = _mat(glow, 0.3)
		tip.emission_enabled = true
		tip.emission = glow
		tip.emission_energy_multiplier = 3.0
		_sphere(root, Vector3.ONE * bit_radius * 1.2, tip, Vector3(0, length + bit_length, 0))


## Heat tool: a grip, a fat barrel and a nozzle with a glowing orange mouth.
static func _heater(root: Node3D, body: Color, radius: float, length: float, nozzle: float) -> void:
	var shell: StandardMaterial3D = _mat(body, 0.45)
	_cyl(root, 0.017, 0.02, 0.11, shell, Vector3(0, -0.04, 0))
	_cyl(root, radius, radius, length, shell, Vector3(0, 0.02 + length * 0.5, 0))
	_cyl(root, radius * 1.02, radius * 1.02, 0.02, _mat(DARK, 0.8), Vector3(0, 0.03, 0))
	_cyl(root, nozzle, radius * 0.8, 0.05, _mat(DARK, 0.7), Vector3(0, 0.045 + length, 0))
	var glow: StandardMaterial3D = _mat(Color(1.0, 0.45, 0.1), 0.3)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.4, 0.1)
	glow.emission_energy_multiplier = 2.5
	_cyl(root, nozzle * 0.8, nozzle * 0.8, 0.004, glow, Vector3(0, 0.072 + length, 0))


static func _cyl(root: Node3D, top: float, bottom: float, height: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 12
	return _add(root, m, mat, pos)


static func _box(root: Node3D, size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	return _add(root, m, mat, pos)


static func _sphere(root: Node3D, size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m: SphereMesh = SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	var mi: MeshInstance3D = _add(root, m, mat, pos)
	mi.scale = size
	return mi


static func _add(root: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func _mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m
