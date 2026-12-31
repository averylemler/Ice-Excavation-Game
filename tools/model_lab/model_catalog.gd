extends RefCounted
## Every model in the game that the model lab can show, and how to build each
## one the way the game does: finds from data/specimens, tools from data/tools,
## props from the prop kits, and the machines, buildings and
## animals built by code. New finds, tools, props and Bearville buildings show
## up by themselves; a new machine needs a line in MACHINES.
## Everything is loaded by path, so the catalogue also runs inside an older
## version of the game: what that version doesn't have yet is left out.
## Dev tool. Must NOT change game state.

const AUTOMATION: String = "res://features/automation/automation_models.gd"
const LINE: String = "res://features/automation/line_machine_models.gd"
const PIT: String = "res://features/machines/pit_machine_models.gd"
## id, name, script, function, arguments ("@root" = built into an empty node,
## "wood" / "metal" / "machine" = the material the level gives it).
const MACHINES: Array[Array] = [
	["ice_robot", "Ice Robot", AUTOMATION, "robot", [0.9]],
	["robot_tripod", "Ice Robot tripod", AUTOMATION, "tripod", []],
	["hopper", "Hopper", AUTOMATION, "hopper", []],
	["block_compactor", "Block Compactor", AUTOMATION, "compactor", []],
	["trading_chute", "Trading Chute", AUTOMATION, "chute", []],
	["conveyor_belt", "Conveyor belt", AUTOMATION, "belt", [Vector3(0.0, 1.0, -2.0), Vector3(0.0, 1.0, 2.0), true, 1.0]],
	["belt_splitter", "Belt Splitter", LINE, "build", ["s"]],
	["sorter", "Sorter", LINE, "build", ["r"]],
	["storage_silo", "Storage Silo", LINE, "build", ["b"]],
	["ice_polisher", "Ice Polisher", LINE, "build", ["p"]],
	# How versions before 2026-12-26 built it.
	["ice_compactor", "Ice compactor", "res://features/machines/machine_view.gd", "add_compactor_model", ["@root", "machine", "metal"]],
	["ice_compactor", "Ice compactor", PIT, "ice_compactor", []],
	["bucket_lift", "Bucket lift crane", PIT, "crane", []],
	["lift_bucket", "Bucket lift bucket", PIT, "bucket", []],
	["ladder", "Ladder", "res://features/machines/ladder.gd", "add_model", ["@root", 3.0, "wood"]],
	["rappel_hook", "Rappel hook and rope", "res://features/rappel/rope.gd", "add_model", ["@root", 3.0, "wood", "metal"]],
	["support_beam", "Support beam", "res://features/cave_ins/support_beam.gd", "add_model", ["@root", 2.6]],
	["hole_cover", "Hole cover", "res://core/prop_kit.gd", "hole_cover", ["@root", 1.6]],
	["bridge", "Bridge", "res://core/prop_kit.gd", "bridge", ["@root", 6.0, 1.6]],
]
const PROPS_SCENE: String = "res://levels/props/dig_site_props.tscn"
## id, name, scene file, node in it ("" = the whole scene).
const SCENES: Array[Array] = [
	["expedition_tent", "Expedition tent", PROPS_SCENE, "Camp/Tent"],
	["tool_shop", "Tool shop table", "res://levels/props/shop_table_model.tscn", ""],
	["bear_stand", "Polar bear's ice stand", "res://levels/props/bear_stand_model.tscn", ""],
	["mountain_range", "Mountain range", PROPS_SCENE, "Mountains/Range0"],
	["dig_here_sign", "Dig here sign", "res://levels/props/dig_here_sign.tscn", ""],
]
const MATERIAL_KINDS: PackedStringArray = ["wood", "metal", "machine"]
const PROP_KITS: PackedStringArray = ["res://core/prop_kit.gd", "res://core/prop_kit_town.gd", "res://core/prop_kit_museum.gd"]
const BEAR_PATH: String = "res://features/village/polar_bear.gd"
## Since this file exists all bears share one body and wear() their clothes.
const BEAR_SKIN_PATH: String = "res://features/village/bear_look.gd"
const POSES: Dictionary[String, int] = {"Stand": 0, "Walk": 1, "Wave": 2, "Work": 3, "Climb": 4}


## The catalogue: one Dictionary per model with id, name, group, source (the
## file to edit), made ("Tripo", "Scene" or "Code"), note, recipe, and for
## bears poses and speed (m/s), for Bearville tints (ice colours) and glow_from.
func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_add_finds(out)
	_add_animals(out)
	_add_buildings(out)
	for m: Array in MACHINES:
		var path: String = m[2]
		if ResourceLoader.exists(path) and _has(path, str(m[3])):
			out.append(_entry(str(m[0]), str(m[1]), "Machines", path, "Code", {"script": path, "func": m[3], "args": m[4]}))
	_add_tools(out)
	_add_props(out)
	for s: Array in SCENES:
		if ResourceLoader.exists(s[2] as String):
			out.append(_entry(str(s[0]), str(s[1]), "Camp", str(s[2]), _made(str(s[2])), {"scene": s[2], "node_path": s[3]}))
	return out


## A new node with the entry's model. Add it to the tree before using it:
## some models build themselves then. Null if this version can't build it.
func build(entry: Dictionary) -> Node3D:
	var recipe: Dictionary = entry["recipe"]
	if recipe.has("find"):
		return _build_find(str(recipe["find"]))
	if recipe.has("bear"):
		return _build_bear(recipe["bear"] as Dictionary)
	if recipe.has("building"):
		return _build_building(recipe["building"] as StringName)
	if recipe.has("scene"):
		return _part_of_scene(str(recipe["scene"]), str(recipe["node_path"]))
	if recipe.has("node"):
		var node: Node3D = (load(recipe["node"] as String) as GDScript).new() as Node3D
		if recipe.has("model"):
			node.set(&"model", recipe["model"])
		if recipe.has("still"):  # the snowbird hides itself until it has a letter to bring
			node.ready.connect(func() -> void:
				node.visible = true
				node.set_process(false))
		return node
	return _call(recipe)


## Every catalogue entry whose id contains `only` ("" = all of them).
func matching(only: String) -> Array[Dictionary]:
	return entries().filter(func(e: Dictionary) -> bool: return only == "" or (e["id"] as String).contains(only))


func _entry(id: String, title: String, group: String, source: String, made: String, recipe: Dictionary) -> Dictionary:
	return {"id": id, "name": title, "group": group, "source": source.trim_prefix("res://"), "made": made,
			"note": "", "recipe": recipe}


func _add_finds(out: Array[Dictionary]) -> void:
	for path: String in _files("res://data/specimens"):
		var def: Resource = load(path)
		var scene: PackedScene = def.get(&"scene")
		if scene == null:
			continue
		var e: Dictionary = _entry(str(def.get(&"id")), str(def.get(&"display_name")), "Finds", scene.resource_path,
				_made(scene.resource_path), {"find": path})
		e["note"] = str(def.get(&"category"))
		out.append(e)


func _add_animals(out: Array[Dictionary]) -> void:
	var village: Resource = _data("res://data/village/village_config.tres")
	var workers: Resource = _data("res://data/workers/worker_config.tres")
	var museum: Resource = _data("res://data/museum/museum_config.tres")
	if village == null or museum == null:
		return
	var trader: PackedScene = village.get(&"bear_model")
	var worker_speed: float = 0.0
	if workers != null and workers.get(&"walk_speed") != null:
		worker_speed = workers.get(&"walk_speed")
	var bears: Array[Dictionary] = [
		{"id": "worker_bear", "name": "Worker bear", "outfit": 0, "speed": worker_speed},
		{"id": "artist_bear", "name": "Bear artist", "outfit": -1, "speed": worker_speed},
		{"id": "polar_bear_trader", "name": "Polar bear trader", "outfit": -2, "speed": village.get(&"walk_speed"),
				"model": trader, "scale": village.get(&"bear_model_scale")}]
	if ResourceLoader.exists(BEAR_SKIN_PATH):
		bears.append({"id": "town_bear", "name": "Bearville bear", "outfit": -3, "speed": worker_speed})
	for b: Dictionary in bears:
		if (b["outfit"] as int) > -2 and not ResourceLoader.exists("res://features/workers/worker_outfit.gd"):
			continue
		var tripo: bool = b.get("model") != null or ResourceLoader.exists(BEAR_SKIN_PATH)
		var file: String = trader.resource_path if trader != null else BEAR_SKIN_PATH if tripo else BEAR_PATH
		var e: Dictionary = _entry(str(b["id"]), str(b["name"]), "Animals", file if tripo else BEAR_PATH,
				"Tripo" if tripo else "Code", {"bear": b})
		e["poses"] = POSES
		e["speed"] = b["speed"]
		out.append(e)
	var owl: PackedScene = museum.get(&"owl_model")
	out.append(_entry("owl_curator", "Owl curator", "Animals", owl.resource_path, _made(owl.resource_path),
			{"node": "res://features/museum/owl_curator.gd", "model": owl}))
	out.append(_entry("snowbird", "Snowbird", "Animals", "res://features/rumors/snowbird.gd", "Code",
			{"node": "res://features/rumors/snowbird.gd", "still": true}))


func _add_buildings(out: Array[Dictionary]) -> void:
	var path: String = "res://features/village/village_buildings.gd"
	var village: Resource = _data("res://data/village/village_config.tres")
	if village == null:
		return
	var kinds: Array = (load(path) as GDScript).get_script_constant_map()["KINDS"]
	for kind: StringName in kinds:
		var e: Dictionary = _entry(kind, String(kind).capitalize(), "Bearville", path, "Code", {"building": kind})
		e["tints"] = village.get(&"layer_colors")
		e["glow_from"] = village.get(&"glow_from_layer")
		out.append(e)
	var sculptures: String = "res://features/workers/sculpture_models.gd"
	if ResourceLoader.exists(sculptures):
		var names: PackedStringArray = (load(sculptures) as GDScript).get_script_constant_map()["NAMES"]
		for i: int in names.size():
			out.append(_entry("sculpture_" + names[i].to_snake_case(), "Ice sculpture: " + names[i], "Bearville", sculptures,
					"Code", {"script": sculptures, "func": "build", "args": [i, Color(0.62, 0.86, 0.96)]}))


func _add_tools(out: Array[Dictionary]) -> void:
	var path: String = "res://features/tools/tool_models.gd"
	for file: String in _files("res://data/tools"):
		var tool: Resource = load(file)
		out.append(_entry("tool_" + str(tool.get(&"id")), str(tool.get(&"display_name")), "Tools", path, "Code",
				{"script": path, "func": "build", "args": [tool.get(&"model")]}))


# Props: every id the prop kits know, named as in the build menu.
func _add_props(out: Array[Dictionary]) -> void:
	var titles: Dictionary[StringName, String] = {&"stove": "Tent stove", &"sculpture": "Ice sculpture (decor)"}
	var building: Resource = _data("res://data/building/building_config.tres")
	var pieces: Array = building.get(&"pieces") if building != null else []
	for piece: Resource in pieces:
		var prop: StringName = piece.get(&"prop")
		if not titles.has(prop):
			titles[prop] = piece.get(&"title")
	var ids: RegEx = RegEx.create_from_string("(?m)^\\t\\t&\"(\\w+)\": ")
	for path: String in PROP_KITS:
		if not ResourceLoader.exists(path):
			continue
		for found: RegExMatch in ids.search_all((load(path) as GDScript).source_code):
			var prop: StringName = found.get_string(1)
			out.append(_entry("prop_" + prop, titles.get(prop, String(prop).capitalize()) as String, "Props", path, "Code",
					{"script": PROP_KITS[0], "func": "build", "args": [prop]}))


# One node of a scene (with its size there, but moved to the origin).
func _part_of_scene(path: String, node_path: String) -> Node3D:
	var root: Node3D = Node3D.new()
	var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	var part: Node3D = scene.get_node(node_path) as Node3D if node_path != "" else scene
	if part != scene:
		part.get_parent().remove_child(part)
		scene.free()
	part.position = Vector3.ZERO
	part.owner = null
	root.add_child(part)
	return root


func _build_find(path: String) -> Node3D:
	return (load("res://features/collection/find_models.gd") as GDScript).call(&"display_model", load(path), 0.0) as Node3D


func _build_bear(b: Dictionary) -> Node3D:
	var bear: Node3D = (load(BEAR_PATH) as GDScript).new() as Node3D
	if ResourceLoader.exists(BEAR_SKIN_PATH):
		var workers: Resource = _data("res://data/workers/worker_config.tres")
		bear.set(&"model_scale", b.get("scale", workers.get(&"bear_scale")))
	if b.get("model") != null:
		bear.set(&"model", b["model"])
		bear.set(&"model_scale", b["scale"])
		bear.set(&"walks", true)
		return bear
	var outfits: GDScript = load("res://features/workers/worker_outfit.gd") as GDScript
	var outfit: int = b["outfit"]
	if outfit < -1:
		bear.call(&"wear", 1 if outfit == -2 else 0)
	elif outfit < 0:
		outfits.call(&"artist", bear)
	else:
		outfits.call(&"crew", bear, outfit)
	return bear


func _build_building(kind: StringName) -> Node3D:
	var config: Resource = load("res://data/village/village_config.tres")
	var building: Node3D = (load("res://features/village/village_building.gd") as GDScript).new() as Node3D
	building.call(&"setup", kind, 0, (config.get(&"layer_colors") as Array)[0], 0.0)
	building.call(&"set_progress", 1.0)
	return building


func _call(recipe: Dictionary) -> Node3D:
	var script: GDScript = load(recipe["script"] as String) as GDScript
	var root: Node3D = null
	var args: Array = []
	for arg: Variant in recipe["args"]:
		if arg is String and arg == "@root":
			root = Node3D.new()
			args.append(root)
		elif arg is String and MATERIAL_KINDS.has(arg as String):
			args.append(_material(arg as String))
		else:
			args.append(arg)
	var made: Variant = script.callv(recipe["func"] as String, args)
	return root if root != null else made as Node3D


# The material the pit level gives its machines (wood_material and so on).
func _material(kind: String) -> Material:
	var state: SceneState = (load("res://levels/pit_site.tscn") as PackedScene).get_state()
	for i: int in state.get_node_count():
		for p: int in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == kind + "_material":
				return state.get_node_property_value(i, p) as Material
	return null


# "Tripo" when a scene shows an imported .glb file, else "Scene".
func _made(path: String) -> String:
	if path.ends_with(".glb"):
		return "Tripo"
	for dep: String in ResourceLoader.get_dependencies(path):
		if dep.contains(".glb"):
			return "Tripo"
	return "Scene"


# A data file, or null if this version of the game doesn't have it.
func _data(path: String) -> Resource:
	return load(path) if ResourceLoader.exists(path) else null


func _has(path: String, method: String) -> bool:
	return (load(path) as GDScript).get_script_method_list().any(
			func(m: Dictionary) -> bool: return m["name"] == method)


func _files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for file: String in ResourceLoader.list_directory(dir):
		if file.ends_with(".tres"):
			out.append(dir.path_join(file))
	return out
