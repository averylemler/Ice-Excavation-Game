extends RefCounted
## The "steps" job: films every bear that walks, at the speed it really walks
## in the game, and draws a paw-step chart: when each paw is on the ground and
## how far it slides. Writes steps.json and (with a display) one chart per
## bear, steps_<id>.png. With --strict it fails when any bear's paws slide.
## Run with --fixed-fps 240 for exact numbers.

const Catalog: GDScript = preload("res://tools/model_lab/model_catalog.gd")
const Bake: GDScript = preload("res://tools/model_lab/model_bake.gd")
const Footfalls: GDScript = preload("res://tools/model_lab/footfalls.gd")
const Chart: GDScript = preload("res://tools/model_lab/step_chart.gd")
const FILM_SECONDS: float = 4.0
## Sole points: this much (share of the bear's height) from its lowest point.
const SOLE: float = 0.04


## Films, measures and draws every walking bear. False if --strict and one slides.
func run(tree: SceneTree, out_dir: String, options: Dictionary[String, String]) -> bool:
	var catalog: RefCounted = Catalog.new()
	var math: RefCounted = Footfalls.new()
	var results: Array[Dictionary] = []
	var list: Array[Dictionary] = catalog.call(&"matching", str(options.get("only", "")))
	for e: Dictionary in list:
		if not e.has("poses"):
			continue
		var speed: float = e["speed"]
		var bear: Node3D = catalog.call(&"build", e)
		tree.root.add_child(bear)
		var soles: Array[Dictionary] = _soles(bear)
		var result: Dictionary = math.call(&"study", await _film(tree, bear, soles, speed), tree.root.get_process_delta_time(), speed)
		bear.queue_free()
		result["id"] = e["id"]
		result["name"] = e["name"]
		for i: int in soles.size():
			((result["paws"] as Array)[i] as Dictionary)["name"] = soles[i]["name"]
		results.append(result)
		print("%s: %s, slides %d mm while the body moves %d mm, at %.1f m/s; legs move for %.2f m/s" % [e["name"], result["verdict"],
				roundi((result["slide"] as float) * 1000.0), roundi((result["travel"] as float) * 1000.0), speed, result["leg_speed"]])
		if DisplayServer.get_name() != "headless":
			await _save_chart(tree, result, out_dir.path_join("steps_%s.png" % e["id"]))
	var file: FileAccess = FileAccess.open(out_dir.path_join("steps.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(results, "\t"))
	return not options.has("strict") or results.all(func(r: Dictionary) -> bool: return r["verdict"] == "pass")


# The points a bear stands on, left and right (it faces +z): {"name", "at":
# Array of [node, point in the node's space]}.
func _soles(bear: Node3D) -> Array[Dictionary]:
	var bake: RefCounted = Bake.new()
	var shapes: Array[Dictionary] = bake.call(&"parts", bear)
	var box: AABB = bake.call(&"bounds", shapes)
	var out: Array[Dictionary] = [{"name": "Left paw", "at": []}, {"name": "Right paw", "at": []}]
	for part: Dictionary in shapes:
		var mesh: Mesh = part["mesh"]
		var xf: Transform3D = (part["xforms"] as Array)[0]
		for v: Vector3 in mesh.get_faces():
			var at: Vector3 = xf * v
			if at.y <= box.position.y + box.size.y * SOLE:
				(out[0 if at.x > 0.0 else 1]["at"] as Array).append([part["node"], v])
	for paw: Dictionary in out:  # a few hundred points are plenty
		var all: Array = paw["at"]
		var every: int = maxi(1, all.size() / 300)
		paw["at"] = range(0, all.size(), every).map(func(i: int) -> Array: return all[i])
	return out


# Walks the bear along +z and notes where its sole points are every frame.
func _film(tree: SceneTree, bear: Node3D, soles: Array[Dictionary], speed: float) -> Array[Dictionary]:
	bear.set(&"pose", (Catalog.get_script_constant_map()["POSES"] as Dictionary)["Walk"])
	for i: int in 5:  # the first frames after starting have uneven lengths
		await tree.process_frame
	var dt: float = tree.root.get_process_delta_time()
	var film: Array[Dictionary] = []
	for i: int in roundi(FILM_SECONDS / dt):
		bear.position.z += speed * dt  # the bear moves its legs right after this, in the same frame
		await tree.process_frame
		var points: Array[PackedVector3Array] = []
		for paw: Dictionary in soles:
			var at: PackedVector3Array = PackedVector3Array()
			for point: Array in paw["at"]:
				at.append((point[0] as Node3D).global_transform * (point[1] as Vector3))
			points.append(at)
		film.append({"points": points})
	return film


func _save_chart(tree: SceneTree, result: Dictionary, path: String) -> void:
	var view: SubViewport = SubViewport.new()
	var chart: Control = Chart.new()
	chart.set(&"result", result)
	view.size = Vector2i(chart.custom_minimum_size)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(chart)
	tree.root.add_child(view)
	for i: int in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(path)
	view.queue_free()
