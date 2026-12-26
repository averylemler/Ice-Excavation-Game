extends RefCounted
## The "shots" job: a picture of each model in the game's own light.
## Options: --scan=<scan.json or models.json> (needed: sizes for framing),
## --only=<part of an id>, --ids=<a,b,c>, --views=front,back,
## --times=day,dusk,night, --size=640x420, --type=png|jpg.
## Files are named <id>_<view>_<time>.

const Catalog: GDScript = preload("res://tools/model_lab/model_catalog.gd")
const Stage: GDScript = preload("res://tools/model_lab/lab_stage.gd")
const WAIT_FRAMES: int = 1
## The sky light the models are lit by is worked out over several frames.
const SKY_FRAMES: int = 24

var _bounds: Dictionary[String, AABB] = {}


## Takes the pictures. Returns false if a model could not be built.
func run(tree: SceneTree, out_dir: String, options: Dictionary[String, String]) -> bool:
	_read_bounds(str(options.get("scan", out_dir.path_join("scan.json"))))
	var size: PackedStringArray = str(options.get("size", "640x420")).split("x")
	var stage: SubViewport = Stage.new()
	stage.call(&"setup", Vector2i(size[0].to_int(), size[1].to_int()))
	tree.root.add_child(stage)
	var catalog: RefCounted = Catalog.new()
	var ids: PackedStringArray = str(options.get("ids", "")).split(",", false)
	var list: Array[Dictionary] = catalog.call(&"matching", str(options.get("only", "")))
	var good: bool = true
	var taken: int = 0
	for time: String in str(options.get("times", "day")).split(","):
		stage.call(&"set_time", time)
		for i: int in SKY_FRAMES:
			await tree.process_frame
		for e: Dictionary in list:
			var id: String = e["id"]
			if (options.has("ids") and not ids.has(id)) or not _bounds.has(id):
				continue
			var model: Node3D = catalog.call(&"build", e)
			if model == null:
				good = false
				continue
			model.process_mode = Node.PROCESS_MODE_DISABLED  # no breathing between pictures
			stage.add_child(model)
			await tree.process_frame
			for view: String in str(options.get("views", "front")).split(","):
				stage.call(&"frame", model.transform * _bounds[id], view)
				var image: Image = await stage.call(&"photo", tree, WAIT_FRAMES)
				var path: String = out_dir.path_join("%s_%s_%s" % [id, view, time])
				if options.get("type", "png") == "jpg":
					image.save_jpg(path + ".jpg", 0.82)
				else:
					image.save_png(path + ".png")
				taken += 1
			stage.remove_child(model)
			model.queue_free()
	print("%d pictures" % taken)
	return good


func _read_bounds(path: String) -> void:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(path))
	for e: Dictionary in list:
		var b: Array = e["bounds"]
		_bounds[str(e["id"])] = AABB(Vector3(b[0] as float, b[1] as float, b[2] as float), Vector3(b[3] as float, b[4] as float, b[5] as float))
