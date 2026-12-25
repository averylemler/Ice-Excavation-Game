extends TestCase
## The model lab (tools/model_lab): every model can be built and measured, the
## fingerprint notices changes, a model can be saved for the web viewer, and
## the paw-step math tells a good walk from a sliding one.

const Catalog: GDScript = preload("res://tools/model_lab/model_catalog.gd")
const Bake: GDScript = preload("res://tools/model_lab/model_bake.gd")
const Footfalls: GDScript = preload("res://tools/model_lab/footfalls.gd")
const DT: float = 0.01
const SPEED: float = 1.0


func test_every_model_builds() -> void:
	var catalog: RefCounted = Catalog.new()
	var bake: RefCounted = Bake.new()
	var ids: Dictionary[String, bool] = {}
	var list: Array[Dictionary] = catalog.call(&"entries")
	check(list.size() > 100, "the catalogue lists the game's models (%d)" % list.size())
	for e: Dictionary in list:
		var id: String = e["id"]
		check(not ids.has(id), "two models are called " + id)
		ids[id] = true
		var model: Node3D = catalog.call(&"build", e)
		check(model != null, id + " can be built")
		if model == null:
			continue
		model.process_mode = Node.PROCESS_MODE_DISABLED
		tree.root.add_child(model)
		var shapes: Array[Dictionary] = bake.call(&"parts", model)
		check(bake.call(&"triangles", shapes) as int > 0, id + " has triangles")
		model.free()
	for id: String in ["woolly_mammoth", "worker_bear", "polar_bear_trader", "hopper", "igloo", "tool_chisel", "prop_bear_poster"]:
		check(ids.has(id), id + " is in the catalogue")


func test_fingerprint_sees_changes() -> void:
	var bake: RefCounted = Bake.new()
	var same: Array[String] = []
	for i: int in 2:
		var pine: Node3D = PropKit.build(&"pine")
		tree.root.add_child(pine)
		same.append(_print_of(bake, pine))
		if i == 1:
			((pine.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color.RED
			check(_print_of(bake, pine) != same[0], "a new colour changes the fingerprint")
			(pine.get_child(0) as Node3D).position.y += 0.1
			var moved: String = _print_of(bake, pine)
			(pine.get_child(0) as Node3D).visible = false
			check(_print_of(bake, pine) != moved, "a hidden part changes the fingerprint")
		pine.free()
	check_eq(same[1], same[0], "the same model has the same fingerprint")


func test_saves_for_the_web() -> void:
	var bake: RefCounted = Bake.new()
	var pine: Node3D = PropKit.build(&"pine")
	tree.root.add_child(pine)
	var path: String = "user://model_lab_test.glb"
	var shapes: Array[Dictionary] = bake.call(&"parts", pine)
	check_eq(bake.call(&"save_glb", shapes, path), "", "saving works")
	var state: GLTFState = GLTFState.new()
	check_eq(GLTFDocument.new().append_from_file(path, state), OK, "the file opens again")
	check_eq(state.get_materials().size(), 3, "one material each for trunk, needles and snow")
	pine.free()
	DirAccess.remove_absolute(path)


func test_planted_paws_do_not_slide() -> void:
	# Stands still for 60% of a 1 s stride, then swings forward through the air.
	var result: Dictionary = _study(func(t: float) -> Vector2:
		var phase: float = fmod(t, 1.0)
		var step: float = floorf(t)
		if phase < 0.6:
			return Vector2(step, 0.0)
		return Vector2(step + smoothstep(0.6, 1.0, phase), 0.1 * sin((phase - 0.6) / 0.4 * PI)))
	check_eq(result["verdict"], "pass", "a proper walk passes")
	check_near(result["cycle"] as float, 1.0, 0.03, "finds the stride")
	check_near(result["slide"] as float, 0.0, 0.01, "no slide")
	var paws: Array = result["paws"]
	check_near((paws[1] as Dictionary)["lands"] as float, 0.5, 0.04, "the second paw lands half a stride later")
	check_near((paws[0] as Dictionary)["ground"] as float, 0.6, 0.05, "on the ground 60% of the time")


func test_skating_is_caught() -> void:
	var result: Dictionary = _study(func(t: float) -> Vector2: return Vector2(t * SPEED + sin(t * TAU) * 0.0001, 0.0))
	check_eq(result["verdict"], "fail", "skating fails")
	check_near(result["slide"] as float, result["travel"] as float, 0.01, "slides as far as the body moves")
	check_eq(((result["paws"] as Array)[0] as Dictionary)["lands"], -1.0, "never lifts")


# Films two paws that move the same way half a second apart; `at` gives a
# paw's place along the walk and its height at a time.
func _study(at: Callable) -> Dictionary:
	var film: Array[Dictionary] = []
	for i: int in 500:
		var points: Array[PackedVector3Array] = []
		for late: float in [0.0, 0.5]:
			var p: Vector2 = at.call(i * DT + 1.0 - late)
			points.append(PackedVector3Array([Vector3(0.0, p.y, p.x), Vector3(0.0, p.y + 0.02, p.x)]))
		film.append({"points": points})
	var math: RefCounted = Footfalls.new()
	return math.call(&"study", film, DT, SPEED) as Dictionary


func _print_of(bake: RefCounted, model: Node3D) -> String:
	var shapes: Array[Dictionary] = bake.call(&"parts", model)
	return str(bake.call(&"fingerprint", model, shapes))
