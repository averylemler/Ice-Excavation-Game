extends RefCounted
## Dev tool: renders the UI icons in assets/ui/icons/ from the game's own
## models (Avery's UI pass): one per tool (tool_<id>), per build menu entry
## (build_<id>), per bear job (job_<role>), and the HUD's coin, pack, find,
## depth and home icons. Each is a 128 px PNG with a see-through background
## and a dark outline. Needs a display/GPU:
##   xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/make_icons.gd
## Re-run it after a model changes, then commit the PNGs.
## (Started by tools/make_icons.gd, because autoloads are not visible to the
## script passed with -s.)

const OUT: String = "res://assets/ui/icons/"
const SIZE: int = 128
const RENDER: int = 256

var _tree: SceneTree = null
var _viewport: SubViewport = SubViewport.new()
var _camera: Camera3D = Camera3D.new()
var _stage: Node3D = Node3D.new()


## Renders every icon, then quits `tree`.
func run(tree: SceneTree) -> void:
	_tree = tree
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_viewport.size = Vector2i(RENDER, RENDER)
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.own_world_3d = true
	tree.root.add_child(_viewport)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.environment.ambient_light_energy = 0.9
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY  # steel needs something to mirror
	env.environment.sky = Sky.new()
	var above: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	above.sky_top_color = Color(0.75, 0.85, 1.0)
	above.sky_horizon_color = Color(1.0, 1.0, 1.0)
	above.ground_horizon_color = Color(0.8, 0.85, 0.92)
	above.ground_bottom_color = Color(0.45, 0.5, 0.58)
	env.environment.sky.sky_material = above
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_viewport.add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.3
	_viewport.add_child(sun)
	_camera.fov = 28.0
	_viewport.add_child(_camera)
	_viewport.add_child(_stage)
	var shapes: GDScript = load("res://tools/make_icons_shapes.gd") as GDScript
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var only: String = args[0] if args.size() > 0 else ""  # e.g. "build_" re-renders just those
	for tool: ToolDefinition in ToolCatalog.get_all():
		if only != "" and not ("tool_" + String(tool.id)).begins_with(only):
			continue
		var model: Node3D = ToolModels.build(tool.model)
		model.rotation_degrees = Vector3(0, 0, -40)
		await _shoot(model, "tool_" + String(tool.id), Vector3(0.0, 0.15, 1.0))
	var list: Dictionary = (shapes.new() as RefCounted).call(&"all")
	for name: String in list:
		if only != "" and not name.begins_with(only):
			continue
		var entry: Array = list[name]
		await _shoot(entry[0] as Node3D, name, entry[1] as Vector3)
	print("icons written to %s" % OUT)
	tree.quit()


# Frames `model` from `view` (direction from the model to the camera) and
# saves it as `name`.png.
func _shoot(model: Node3D, name: String, view: Vector3) -> void:
	for child: Node in _stage.get_children():
		child.free()
	_stage.add_child(model)
	await _tree.process_frame
	var box: AABB = _bounds(model)
	var center: Vector3 = box.get_center()
	var radius: float = maxf(box.size.length() * 0.5, 0.01)
	var distance: float = radius / sin(deg_to_rad(_camera.fov * 0.5)) * 0.92
	_camera.position = center + view.normalized() * distance
	_camera.look_at(center, Vector3.UP if absf(view.normalized().y) < 0.99 else Vector3.FORWARD)
	_camera.near = maxf(distance - radius * 2.0, 0.005)
	_camera.far = distance + radius * 2.0
	for i: int in 4:
		await _tree.process_frame
	var image: Image = _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	image = _outline(image)
	var err: Error = image.save_png(OUT + name + ".png")
	print("%s: %s" % [name, error_string(err)])


func _bounds(node: Node) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for child: Node in node.find_children("*", "GeometryInstance3D", true, false):
		var visual: GeometryInstance3D = child as GeometryInstance3D
		if not visual.visible:
			continue
		var part: AABB = visual.global_transform * visual.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


# A 3 px dark outline around the shape, so icons read on any panel.
func _outline(image: Image) -> Image:
	var out: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var edge: Color = Color(0.04, 0.08, 0.13, 0.9)
	for y: int in SIZE:
		for x: int in SIZE:
			var here: Color = image.get_pixel(x, y)
			var near: float = 0.0
			for dy: int in range(-3, 4):
				for dx: int in range(-3, 4):
					if dx * dx + dy * dy > 9:
						continue
					var px: int = clampi(x + dx, 0, SIZE - 1)
					var py: int = clampi(y + dy, 0, SIZE - 1)
					near = maxf(near, image.get_pixel(px, py).a)
			var under: Color = Color(edge, edge.a * near)
			out.set_pixel(x, y, under.blend(here))
	return out
