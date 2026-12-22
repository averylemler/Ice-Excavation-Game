extends RefCounted
## Dev tool helper for tools/make_icons.gd: the little scenes the build,
## job and HUD icons are rendered from, built from the game's own models
## (AutomationModels, ToolModels) and ShapeKit shapes.

const WOOD: Color = Color(0.62, 0.42, 0.24)
const ICE: Color = Color(0.7, 0.92, 1.0)
const GOLD: Color = Color(1.0, 0.78, 0.25)
const VIEW: Vector3 = Vector3(0.9, 0.55, 1.0)
const FRONT: Vector3 = Vector3(0.0, 0.1, 1.0)


## name -> [Node3D, view direction].
func all() -> Dictionary:
	return {
		"build_ladder": [_ladder(), FRONT + Vector3(0.4, 0, 0)],
		"build_support_beam": [_beam(), VIEW],
		"build_rappel_rope": [_rope(), FRONT + Vector3(0.3, 0, 0)],
		"build_ice_compactor": [_ice_compactor(), VIEW],
		"build_ice_robot": [AutomationModels.robot(0.35), VIEW],
		"build_hopper": [AutomationModels.hopper(), VIEW],
		"build_conveyor_belt": [AutomationModels.belt(Vector3(-1.2, 0, 0), Vector3(1.2, 0, 0), true, 0.0), VIEW],
		"build_block_compactor": [AutomationModels.compactor(), VIEW],
		"build_lamppost": [PropKit.build(&"lamppost"), FRONT + Vector3(0.3, 0.1, 0)],
		"build_hole_cover": [_cover(), VIEW],
		"build_bridge": [_bridge(), VIEW],
		"build_decor": [PropKit.build(&"pine"), FRONT + Vector3(0.3, 0.1, 0)],
		"build_trading_chute": [AutomationModels.chute(), VIEW],
		"build_belt_splitter": [LineMachineModels.build(LineMachineList.SPLITTER), VIEW],
		"build_storage_silo": [LineMachineModels.build(LineMachineList.SILO), VIEW],
		"build_ice_polisher": [LineMachineModels.build(LineMachineList.POLISHER), VIEW],
		"build_ice_sorter": [LineMachineModels.build(LineMachineList.SORTER), VIEW],
		"job_digger": [_pick(), FRONT],
		"job_hauler": [_blocks(), VIEW],
		"job_operator": [_operator(), VIEW],
		"job_idle": [_text("Zz", Color(0.67, 0.9, 1.0)), FRONT],
		"job_artist": [_brush(), FRONT],
		"home": [_igloo(), VIEW],
		"coin": [_coin(), FRONT],
		"pack": [_pack(), VIEW],
		"find": [_find(), VIEW],
		"depth": [_depth(), FRONT],
	}


static func _tilted(node: Node3D) -> Node3D:
	node.rotation_degrees = Vector3(0, 0, -40)
	return node


static func _pick() -> Node3D:
	var root: Node3D = Node3D.new()
	ShapeKit.stick(root, Vector3(-0.55, -0.55, 0), Vector3(0.4, 0.4, 0), 0.06, ShapeKit.mat(WOOD, 0.7))
	var steel: StandardMaterial3D = ShapeKit.mat(Color(0.62, 0.66, 0.72), 0.3)
	ShapeKit.stick(root, Vector3(0.05, 0.75, 0), Vector3(0.75, 0.05, 0), 0.07, steel)
	ShapeKit.stick(root, Vector3(0.75, 0.05, 0), Vector3(0.82, -0.12, 0), 0.04, steel)
	ShapeKit.stick(root, Vector3(0.05, 0.75, 0), Vector3(-0.12, 0.82, 0), 0.04, steel)
	return root


static func _ladder() -> Node3D:
	var root: Node3D = Node3D.new()
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.8)
	for x: float in [-0.25, 0.25]:
		ShapeKit.box(root, Vector3(0.07, 1.6, 0.07), wood, Vector3(x, 0.8, 0))
	for i: int in 5:
		ShapeKit.box(root, Vector3(0.5, 0.05, 0.05), wood, Vector3(0, 0.2 + i * 0.3, 0))
	return root


static func _beam() -> Node3D:
	var root: Node3D = Node3D.new()
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD.darkened(0.1), 0.85)
	ShapeKit.box(root, Vector3(0.22, 1.5, 0.22), wood, Vector3(0, 0.75, 0))
	ShapeKit.box(root, Vector3(1.0, 0.16, 0.3), wood, Vector3(0, 1.58, 0))
	ShapeKit.box(root, Vector3(0.6, 0.1, 0.4), ShapeKit.mat(Color(0.5, 0.5, 0.52), 0.7), Vector3(0, 0.05, 0))
	ShapeKit.box(root, Vector3(1.2, 0.2, 0.5), ShapeKit.mat(ICE, 0.2), Vector3(0, 1.76, 0))
	return root


static func _rope() -> Node3D:
	var root: Node3D = Node3D.new()
	var metal: StandardMaterial3D = ShapeKit.mat(Color(0.55, 0.57, 0.6), 0.35)
	ShapeKit.box(root, Vector3(0.5, 0.08, 0.2), metal, Vector3(0, 1.6, 0))
	ShapeKit.stick(root, Vector3(0, 1.6, 0), Vector3(0.05, 0.1, 0), 0.035, ShapeKit.mat(Color(0.95, 0.6, 0.15), 0.8))
	ShapeKit.box(root, Vector3(1.2, 0.1, 0.5), ShapeKit.mat(ICE, 0.2), Vector3(-0.45, 1.68, 0))
	return root


static func _ice_compactor() -> Node3D:
	var root: Node3D = Node3D.new()
	ShapeKit.box(root, Vector3(0.8, 0.9, 0.7), ShapeKit.mat(Color(0.35, 0.55, 0.75), 0.5), Vector3(0, 0.45, 0))
	ShapeKit.box(root, Vector3(0.6, 0.12, 0.5), ShapeKit.mat(Color(0.2, 0.22, 0.25), 0.5), Vector3(0, 1.0, 0))
	ShapeKit.box(root, Vector3(0.35, 0.35, 0.35), ShapeKit.mat(ICE, 0.2), Vector3(0, 0.3, 0.45))
	return root


static func _blocks() -> Node3D:
	var root: Node3D = Node3D.new()
	var ice: StandardMaterial3D = ShapeKit.mat(ICE, 0.15)
	ShapeKit.box(root, Vector3(0.5, 0.4, 0.4), ice, Vector3(-0.28, 0.2, 0))
	ShapeKit.box(root, Vector3(0.5, 0.4, 0.4), ice, Vector3(0.28, 0.2, 0))
	ShapeKit.box(root, Vector3(0.5, 0.4, 0.4), ShapeKit.mat(ICE.lightened(0.2), 0.15), Vector3(0, 0.6, 0))
	return root


static func _operator() -> Node3D:
	var root: Node3D = Node3D.new()
	var press: Node3D = AutomationModels.compactor()
	press.scale = Vector3.ONE * 0.7
	root.add_child(press)
	ShapeKit.box(root, Vector3(0.6, 0.6, 0.6), ShapeKit.mat(Color(0.3, 0.85, 0.45), 0.4, 0.3), Vector3(1.2, 0.3, 0.6))
	return root


static func _text(value: String, color: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var label: Label3D = Label3D.new()
	label.text = value
	label.font_size = 160
	label.pixel_size = 0.01
	UiStyle.sign_text(label, true, color)
	label.shaded = false
	root.add_child(label)
	ShapeKit.box(root, Vector3(1.4, 0.02, 0.02), ShapeKit.mat(Color(0, 0, 0, 0)), Vector3(0, -0.8, 0)).visible = false
	return root


static func _brush() -> Node3D:
	var root: Node3D = Node3D.new()
	ShapeKit.stick(root, Vector3(-0.5, -0.5, 0), Vector3(0.3, 0.3, 0), 0.05, ShapeKit.mat(WOOD, 0.7))
	ShapeKit.stick(root, Vector3(0.3, 0.3, 0), Vector3(0.5, 0.5, 0), 0.08, ShapeKit.mat(Color(0.75, 0.75, 0.78), 0.3))
	ShapeKit.stick(root, Vector3(0.5, 0.5, 0), Vector3(0.68, 0.68, 0), 0.07, ShapeKit.mat(Color(0.95, 0.35, 0.5), 0.8))
	return root


static func _igloo() -> Node3D:
	var root: Node3D = Node3D.new()
	var snow: StandardMaterial3D = ShapeKit.mat(Color(0.96, 0.98, 1.0), 0.6)
	ShapeKit.sphere(root, Vector3(1.6, 1.4, 1.6), snow, Vector3(0, 0, 0))
	ShapeKit.box(root, Vector3(0.5, 0.5, 0.6), snow, Vector3(0, 0.22, 0.75))
	ShapeKit.box(root, Vector3(0.3, 0.36, 0.1), ShapeKit.mat(Color(0.15, 0.22, 0.32), 0.8), Vector3(0, 0.2, 1.06))
	ShapeKit.box(root, Vector3(2.0, 0.02, 2.0), snow, Vector3(0, -0.01, 0)).visible = false
	return root


static func _coin() -> Node3D:
	var root: Node3D = Node3D.new()
	var coin: MeshInstance3D = ShapeKit.cylinder(root, 0.5, 0.5, 0.12, ShapeKit.mat(GOLD, 0.35, 0.15), Vector3.ZERO)
	coin.rotation_degrees = Vector3(90, 0, 0)
	var mark: Label3D = Label3D.new()
	mark.text = "$"
	mark.font_size = 96
	mark.pixel_size = 0.0065
	UiStyle.sign_text(mark, true, Color(0.62, 0.42, 0.08))
	mark.outline_size = 0
	mark.position = Vector3(0, 0.02, 0.07)
	root.add_child(mark)
	return root


static func _pack() -> Node3D:
	var root: Node3D = Node3D.new()
	var cloth: StandardMaterial3D = ShapeKit.mat(Color(0.25, 0.55, 0.9), 0.8)
	ShapeKit.capsule(root, 0.35, 1.1, cloth, Vector3(0, 0.55, 0))
	ShapeKit.box(root, Vector3(0.5, 0.35, 0.2), ShapeKit.mat(Color(0.2, 0.45, 0.78), 0.8), Vector3(0, 0.4, 0.3))
	ShapeKit.box(root, Vector3(0.62, 0.06, 0.6), ShapeKit.mat(Color(0.55, 0.36, 0.2), 0.7), Vector3(0, 0.75, 0.05))
	ShapeKit.box(root, Vector3(0.36, 0.22, 0.3), ShapeKit.mat(ICE, 0.15), Vector3(0, 1.08, 0))
	return root


static func _find() -> Node3D:
	var root: Node3D = Node3D.new()
	ShapeKit.box(root, Vector3(0.9, 0.8, 0.8), ShapeKit.mat(ICE, 0.15), Vector3(0, 0.4, 0))
	ShapeKit.sphere(root, Vector3(0.5, 0.5, 0.5), ShapeKit.mat(Color(1.0, 0.68, 0.25), 0.4, 0.5), Vector3(0.1, 0.45, 0.38))
	return root


static func _depth() -> Node3D:
	var root: Node3D = Node3D.new()
	var blue: StandardMaterial3D = ShapeKit.mat(Color(0.67, 0.9, 1.0), 0.5, 0.2)
	ShapeKit.box(root, Vector3(0.24, 0.6, 0.1), blue, Vector3(0, 0.55, 0))
	var head: PrismMesh = PrismMesh.new()
	head.size = Vector3(0.7, 0.45, 0.1)
	var tip: MeshInstance3D = ShapeKit.add(root, head, blue, Vector3(0, 0.05, 0))
	tip.rotation_degrees = Vector3(0, 0, 180)
	ShapeKit.box(root, Vector3(0.9, 0.08, 0.1), ShapeKit.mat(Color(0.95, 0.97, 1.0), 0.6), Vector3(0, 1.0, 0))
	return root


static func _cover() -> Node3D:
	var root: Node3D = Node3D.new()
	var lid: Node3D = PropKit.hole_cover(root, 1.2)
	lid.rotation.x = -0.6  # half open, like a trap door
	return root


static func _bridge() -> Node3D:
	var root: Node3D = Node3D.new()
	PropKit.bridge(root, 3.0, 1.2)
	return root
