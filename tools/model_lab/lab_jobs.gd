extends RefCounted
## Runs one job of the model lab (see lab.gd), then quits with exit code 0,
## or 1 when something went wrong (a model that can't be built, paws that
## slide in the "steps" job with --strict).

const Catalog: GDScript = preload("res://tools/model_lab/model_catalog.gd")
const Bake: GDScript = preload("res://tools/model_lab/model_bake.gd")
const MovingBake: GDScript = preload("res://tools/model_lab/moving_bake.gd")
## Jobs with their own script, lab_<job>.gd.
const JOBS: PackedStringArray = ["shots", "compare", "steps"]
## Run with --fixed-fps 60: recorded loops count frames.
const FPS: float = 60.0

var tree: SceneTree = null
var out_dir: String = ""
var options: Dictionary[String, String] = {}


## Reads the command line and runs the job.
func run(p_tree: SceneTree, args: PackedStringArray) -> void:
	tree = p_tree
	if args.size() < 2:
		print("usage: lab.gd -- <web|scan|shots|compare|steps> <folder> [--only=id]")
		tree.quit(1)
		return
	if DisplayServer.get_name() == "headless" and args[0] != "steps":
		print("This job draws: run it without --headless (on a server, under xvfb-run).")
		tree.quit(1)
		return
	out_dir = args[1]
	for arg: String in args.slice(2):
		options[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1) if arg.contains("=") else "1"
	DirAccess.make_dir_recursive_absolute(out_dir)
	if args[0] == "web" or args[0] == "scan":
		tree.quit(0 if await _models(args[0] == "web") else 1)
		return
	var script: GDScript = load("res://tools/model_lab/lab_%s.gd" % args[0]) as GDScript if args[0] in JOBS else null
	if script == null or not script.can_instantiate():
		print("no job called ", args[0])
		tree.quit(1)
		return
	var job: RefCounted = script.new()
	var good: bool = await job.call(&"run", tree, out_dir, options)
	tree.quit(0 if good else 1)


# Builds every model, measures it, and (for the web) saves it as a .glb.
func _models(web: bool) -> bool:
	var catalog: RefCounted = Catalog.new()
	var bake: RefCounted = Bake.new()
	var moving: RefCounted = MovingBake.new()
	var list: Array[Dictionary] = catalog.call(&"matching", options.get("only", ""))
	var bad: int = 0
	if web:
		DirAccess.make_dir_recursive_absolute(out_dir.path_join("models"))
	for e: Dictionary in list:
		var model: Node3D = catalog.call(&"build", e)
		if model == null:
			print("CANNOT BUILD ", e["id"])
			bad += 1
			continue
		tree.root.add_child(model)
		await tree.process_frame
		await tree.process_frame
		var shapes: Array[Dictionary] = bake.call(&"parts", model)
		var box: AABB = bake.call(&"bounds", shapes)
		e["triangles"] = bake.call(&"triangles", shapes)
		e["size"] = [snappedf(box.size.x, 0.001), snappedf(box.size.y, 0.001), snappedf(box.size.z, 0.001)]
		e["bounds"] = [box.position.x, box.position.y, box.position.z, box.size.x, box.size.y, box.size.z]
		e["labels"] = bake.call(&"labels", model)
		if e["triangles"] as int == 0:
			print("EMPTY ", e["id"])
			bad += 1
		elif web:
			var path: String = out_dir.path_join("models/%s.glb" % e["id"])
			var error: String = moving.call(&"save_glb", model, await _clips(model, moving, e["speed"] as float), path) \
					if e.has("poses") else bake.call(&"save_glb", shapes, path)
			if error != "":
				print(error)
				bad += 1
		else:
			e["print"] = bake.call(&"fingerprint", model, shapes)
		if e.has("tints"):
			e["tints"] = (e["tints"] as Array).map(func(c: Color) -> String: return c.to_html(false))
		e.erase("recipe")
		e.erase("poses")
		model.queue_free()
	var file: FileAccess = FileAccess.open(out_dir.path_join("models.json" if web else "scan.json"), FileAccess.WRITE)
	var lines: Array = list.map(func(e: Dictionary) -> String: return JSON.stringify(e))
	file.store_string("[\n%s\n]\n" % ",\n".join(PackedStringArray(lines)))
	print("%d models, %d problems" % [list.size(), bad])
	return bad == 0


# Films a bear in each pose, one loop each ({pose: {"seconds", "frames"}}).
# It really walks and climbs, since its feet follow the ground it covers.
func _clips(bear: Node3D, bake: RefCounted, speed: float) -> Dictionary:
	const CLIMB: float = 1.2  # m/s and m per loop
	const CLIMB_LOOP: float = 0.6
	var loops: Dictionary[String, float] = {"Stand": TAU / 1.6, "Walk": bear.call(&"walk_cycle", speed), "Wave": TAU / 9.0,
			"Work": TAU / 4.5, "Climb": CLIMB_LOOP / CLIMB}
	var out: Dictionary = {}
	for pose: String in loops:
		var move: Vector3 = Vector3(0.0, 0.0, speed) if pose == "Walk" else Vector3(0.0, CLIMB, 0.0) if pose == "Climb" else Vector3.ZERO
		bear.set(&"pose", (Catalog.get_script_constant_map()["POSES"] as Dictionary)[pose])
		for i: int in 90:  # until the last pose has faded out
			bear.position += move / FPS
			await tree.process_frame
		var frames: Array[Dictionary] = []
		for i: int in roundi(loops[pose] * FPS):
			bear.position += move / FPS
			await tree.process_frame
			frames.append(bake.call(&"pose_of", bear))
		frames.append(frames[0])
		out[pose] = {"seconds": loops[pose], "frames": frames}
	bear.set(&"pose", 0)
	return out
