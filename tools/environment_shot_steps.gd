extends RefCounted
## Steps of tools/environment_shots.gd: builds each set with the game's own
## EnvironmentSet and photographs it. Must NOT change game data.

const LOOKS: String = "res://data/environments/looks/%s.tres"
const HEARTHSTAR: String = "res://data/hearthstar/hearthstar_config.tres"
const ORDER: Array[String] = ["blue", "green", "amber", "red", "pink"]
const SIZE: Vector2i = Vector2i(1600, 900)
const PIT_HOLE: float = 27.0
const TOWN_CLEARING: float = 62.0

## Set -> list of [name, camera position, look-at, field of view].
const VIEWS: Dictionary = {
	"land": [
		["wide", Vector3(26, 13, 52), Vector3(-18, 13, -60), 62.0],
		["walk", Vector3(-34, 2.2, 30), Vector3(-60, 11, -60), 65.0],
	],
	"town": [
		["street", Vector3(6.5, 5.2, 37), Vector3(-0.5, 2.6, 8), 55.0],
		["square", Vector3(-9, 10, 27), Vector3(1.5, 0.5, 2), 60.0],
	],
	"city": [
		["gate", Vector3(3, 9, 54), Vector3(0, 12, -30), 62.0],
		["square", Vector3(3.6, 2.6, 13.5), Vector3(-1.2, 3.4, -10), 60.0],
		["bear", Vector3(-3.2, 1.9, 6.4), Vector3(-4.3, 1.5, 1.2), 45.0],
	],
}

var _tree: SceneTree = null
var _out: String = ""


## Takes the pictures and quits.
func run(tree: SceneTree, out_dir: String, ids: PackedStringArray, sets: PackedStringArray) -> void:
	_tree = tree
	_out = out_dir
	DirAccess.make_dir_recursive_absolute(out_dir)
	tree.root.size = SIZE
	# Only the frames of a picture are drawn. Run with --fixed-fps 60; remove
	# this if a set ever uses GPU particles, which advance on drawn frames only.
	RenderingServer.render_loop_enabled = false
	for id: String in ids:
		var look: EnvironmentLook = load(LOOKS % id) as EnvironmentLook
		for kind: String in sets:
			if kind == "finds":
				await _finds(look)
			else:
				await _build_set(kind, look)
	tree.quit()


func _build_set(kind: String, look: EnvironmentLook) -> void:
	var layout: EnvironmentLayout = {"land": look.scenery, "town": look.town, "city": look.city}[kind]
	if layout == null:
		return
	var stage: Node3D = Node3D.new()
	_tree.root.add_child(stage)
	var world: WorldEnvironment = WorldEnvironment.new()
	stage.add_child(world)
	var built: EnvironmentSet = EnvironmentSet.new()
	stage.add_child(built)
	built.build(layout, look)
	if kind == "town" and look.scenery != null:
		built.build(look.scenery, look, TOWN_CLEARING)
	if kind == "city":
		world.environment = EnvironmentSky.cavern(look)
		_city_lights(stage, look)
		var piece: Node3D = HearthstarModel.loose_piece(load(HEARTHSTAR) as HearthstarConfig, ORDER.find(String(look.id)), 1.0)
		piece.position = Vector3(0, 2.1, 0)
		stage.add_child(piece)
	else:
		world.environment = EnvironmentSky.outdoors(look)
		stage.add_child(EnvironmentSky.sun(look))
		built.add_ground(look, PIT_HOLE if kind == "land" else 0.0)
		if kind == "land":
			stage.add_child(_pit(look))
		if look.has_aurora:
			stage.add_child(EnvironmentSky.aurora(420.0))
	for view: Array in VIEWS[kind]:
		await _shoot(stage, "%s_%s_%s" % [look.id, kind, view[0]], view[1] as Vector3, view[2] as Vector3, view[3] as float)
	stage.queue_free()
	await _tree.process_frame


# A stand-in pit whose wall shows the seven ice colours.
func _pit(look: EnvironmentLook) -> Node3D:
	var root: Node3D = Node3D.new()
	var depth: float = 0.0
	for i: int in 7:
		var r: float = PIT_HOLE - i * 2.6
		for part: int in 2:  # the wall of this layer, then its ledge
			var tube: CylinderMesh = CylinderMesh.new()
			tube.radial_segments = 72
			tube.cap_top = false
			tube.cap_bottom = false
			tube.top_radius = r if part == 0 else r - 0.3
			tube.bottom_radius = r - 0.3 if part == 0 else r - 2.6
			tube.height = 2.4 if part == 0 else 0.05
			var mat: StandardMaterial3D = EnvironmentMaterials.surface("CAVE", look).duplicate() as StandardMaterial3D
			mat.albedo_texture = null
			mat.albedo_color = look.layer_colors[i]
			mat.uv1_scale = Vector3(16, 1, 1)
			tube.material = mat
			var view: MeshInstance3D = MeshInstance3D.new()
			view.mesh = tube
			view.position.y = depth - tube.height * 0.5
			depth -= tube.height
			root.add_child(view)
	return root


# Daylight through the hole in the roof, and warm light in the square.
func _city_lights(stage: Node3D, look: EnvironmentLook) -> void:
	var beam: SpotLight3D = SpotLight3D.new()
	beam.position = Vector3(8, 62, 6)
	beam.rotation_degrees = Vector3(-84, 0, 0)
	beam.spot_range = 120.0
	beam.spot_angle = 52.0
	beam.light_energy = 26.0
	beam.light_color = look.layer_colors[0]
	beam.shadow_enabled = true
	stage.add_child(beam)
	for at: Vector3 in [Vector3(-7.6, 3, 3.2), Vector3(7.6, 3, 3.2), Vector3(-4, 3, 20), Vector3(4, 3, 27), Vector3(-4, 3, 41), Vector3(0, 9, -42), Vector3(-26, 8, -20), Vector3(26, 8, -22)]:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.position = at
		lamp.light_color = look.window_color
		lamp.light_energy = 5.0
		lamp.omni_range = 22.0
		stage.add_child(lamp)


# The pit's 25 finds on a table of ice, all scaled to the same size.
func _finds(look: EnvironmentLook) -> void:
	var stage: Node3D = Node3D.new()
	_tree.root.add_child(stage)
	var world: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = EnvironmentSky.outdoors(load(LOOKS % "blue") as EnvironmentLook)
	env.background_mode = Environment.BG_COLOR
	env.background_color = look.layer_colors[5].lerp(Color(0.16, 0.18, 0.21), 0.75)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.ambient_light_energy = 0.3
	env.glow_enabled = false
	env.fog_enabled = false
	world.environment = env
	stage.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	stage.add_child(sun)
	var i: int = 0
	for id: StringName in look.find_ids:
		var def: SpecimenDefinition = find_definition(id)
		if def != null:
			var model: Node3D = def.scene.instantiate() as Node3D
			stage.add_child(model)
			var box: AABB = _visible_box(model)
			var k: float = 1.5 / maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.01))
			model.scale = Vector3.ONE * k
			model.rotation.y = 0.45
			model.position = Vector3((i % 7 - 3) * 1.75, (1.5 - i / 7) * 1.75, 0.0) - model.basis * box.get_center()
		i += 1
	await _shoot(stage, "%s_finds" % look.id, Vector3(0, 1.4, 13), Vector3(0, 0, 0), 32.0)
	stage.queue_free()
	await _tree.process_frame


## The definition of a find, from the live finds or the ones waiting here.
static func find_definition(id: StringName) -> SpecimenDefinition:
	for folder: String in ["res://data/specimens/", "res://data/environments/finds/"]:
		if ResourceLoader.exists(folder + id + ".tres"):
			return load(folder + id + ".tres") as SpecimenDefinition
	push_warning("No find called %s" % id)
	return null


func _visible_box(model: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = node as MeshInstance3D
		if not view.is_visible_in_tree():
			continue
		var part: AABB = model.global_transform.affine_inverse() * view.global_transform * view.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


func _shoot(stage: Node3D, name: String, from: Vector3, to: Vector3, fov: float) -> void:
	var cam: Camera3D = Camera3D.new()
	cam.fov = fov
	cam.far = 1500.0
	stage.add_child(cam)
	cam.look_at_from_position(from, to)
	cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i: int in 2:
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	_tree.root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name], 0.92)
	print("shot ", name)
	cam.queue_free()
