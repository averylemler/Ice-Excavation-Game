class_name GameViewerPictures
extends RefCounted
## Renders the pictures on the game viewer page from the game's own models:
## one sheet with every find, one with the shop's tool icons, each a WebP
## data URL. Needs a display; headless gives no find pictures, only icons.
## Must NOT write any files.

const ICONS: String = "res://assets/ui/icons/tool_%s.png"
const VIEW: Vector3 = Vector3(0.75, 0.45, 1.0)
const FOV: float = 26.0
const QUALITY: float = 0.82

var _config: GameViewerConfig = null
var _viewport: SubViewport = SubViewport.new()
var _camera: Camera3D = Camera3D.new()
var _stage: Node3D = Node3D.new()


func _init(config: GameViewerConfig) -> void:
	_config = config


## {finds, icons}: each {url, columns, rows, ids}, or null without pictures.
func render(tree: SceneTree, data: GameViewerData) -> Dictionary:
	var icon_ids: PackedStringArray = PackedStringArray()
	var icons: Array[Image] = []
	for tool: ToolDefinition in data.tools:
		var path: String = ICONS % tool.id
		if ResourceLoader.exists(path):
			icon_ids.append(tool.id)
			icons.append((load(path) as Texture2D).get_image())
	var out: Dictionary = {"icons": _sheet(icons, icon_ids, _config.icon_size), "finds": null}
	if DisplayServer.get_name() == "headless":
		_viewport.free()
		_camera.free()
		_stage.free()
		return out
	_build_studio(tree)
	var find_ids: PackedStringArray = PackedStringArray()
	var shots: Array[Image] = []
	for find: SpecimenDefinition in data.finds:
		find_ids.append(find.id)
		shots.append(await _shoot(tree, find))
	out["finds"] = _sheet(shots, find_ids, _config.picture_size)
	_viewport.queue_free()
	return out


func _build_studio(tree: SceneTree) -> void:
	_viewport.size = Vector2i.ONE * _config.picture_size * 2
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(_viewport)
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.87, 1.0)
	world.environment.ambient_light_energy = 0.9
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_viewport.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.light_energy = 1.4
	_viewport.add_child(sun)
	_camera.fov = FOV
	_viewport.add_child(_camera)
	_viewport.add_child(_stage)


func _shoot(tree: SceneTree, find: SpecimenDefinition) -> Image:
	for child: Node in _stage.get_children():
		child.free()
	var model: Node3D = FindModels.display_model(find, 1.0)
	_stage.add_child(model)
	var box: AABB = FindModels.visual_bounds(model)
	var distance: float = box.size.length() * 0.5 / sin(deg_to_rad(FOV * 0.5)) * 0.94
	_camera.position = box.get_center() + VIEW.normalized() * distance
	_camera.look_at(box.get_center())
	for i: int in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	return _viewport.get_texture().get_image()


func _sheet(images: Array[Image], ids: PackedStringArray, edge: int) -> Dictionary:
	var columns: int = _config.sheet_columns
	var rows: int = ceili(float(images.size()) / columns)
	var sheet: Image = Image.create(columns * edge, maxi(rows, 1) * edge, false, Image.FORMAT_RGBA8)
	for i: int in images.size():
		var image: Image = images[i]
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(edge, edge, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image, Rect2i(0, 0, edge, edge), Vector2i(i % columns, i / columns) * edge)
	return {
		"url": "data:image/webp;base64," + Marshalls.raw_to_base64(sheet.save_webp_to_buffer(true, QUALITY)),
		"columns": columns, "rows": rows, "ids": ids,
	}
