extends TestCase
## The five environments' art: every look is complete, every find works like
## the finds already in the game, and no find belongs to two environments.

const IDS: Array[String] = ["blue", "green", "amber", "red", "pink"]
const FINDS: String = "res://data/environments/finds/"
const SLOTS: Array[String] = ["ICE", "ROOF", "PAVE", "CAVE", "SNOW", "CLOTH", "GLOW", "CLEAR", "SHARD", "FLAME",
	"WATER", "LAVA", "EARTH", "FOLIAGE", "DEEP", "PALE"]

var _made: Array[Node] = []


func after_each() -> void:
	for n: Node in _made:
		n.queue_free()
	_made.clear()
	await wait_frames(1)


func _look(id: String) -> EnvironmentLook:
	return load("res://data/environments/looks/%s.tres" % id) as EnvironmentLook


func _find_paths() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(FINDS):
		if file.ends_with(".tres"):
			out.append(FINDS + file)
	return out


func test_every_pit_has_25_finds_and_none_repeat() -> void:
	var seen: Dictionary[StringName, String] = {}
	for id: String in IDS:
		var look: EnvironmentLook = _look(id)
		check_eq(look.find_ids.size(), 25, "%s: 25 finds" % id)
		for find: StringName in look.find_ids:
			check(not seen.has(find), "%s is only in one pit" % find)
			seen[find] = id
			check(ResourceLoader.exists("res://data/specimens/%s.tres" % find)
				or ResourceLoader.exists(FINDS + "%s.tres" % find), "%s has a definition" % find)


func test_new_finds_are_not_in_play_yet() -> void:
	for path: String in _find_paths():
		check(not ResourceLoader.exists("res://data/specimens/" + path.get_file()), "%s waits for the go-ahead" % path.get_file())


func test_new_finds_fit_their_blocks_and_use_cheap_shapes() -> void:
	var paths: PackedStringArray = _find_paths()
	check(paths.size() >= 85, "84 new finds and the Ember Dragon")
	for path: String in paths:
		var def: SpecimenDefinition = load(path) as SpecimenDefinition
		check_eq(String(def.id), path.get_file().get_basename(), "%s: id matches its file" % path)
		check(def.description != "" and def.base_bonus > 0, "%s: has a description and a reward" % path)
		var s: Specimen = def.scene.instantiate() as Specimen
		tree.root.add_child(s)
		_made.append(s)
		s.setup(def)
		check_eq(s.probe_positions_block().size(), def.sample_point_count, "%s: all sample points placed" % path)
		check(s.shape.part_count() <= 128, "%s: at most 128 stand-in parts" % path)
		var box: AABB = s.shape.bounds()
		var block: AABB = AABB(Vector3.ZERO, def.block_size).grow(-def.cell_size * 2.0)
		check(block.encloses(AABB(box.position + def.block_size * def.position_in_block, box.size)), "%s: fits inside its ice block" % path)


func test_looks_are_complete() -> void:
	for id: String in IDS:
		var look: EnvironmentLook = _look(id)
		check_eq(look.layer_names.size(), 7, "%s: 7 layer names" % id)
		check_eq(look.layer_colors.size(), 7, "%s: 7 layer colours" % id)
		check(look.lost_bear != null and look.town_name != "" and look.city_name != "", "%s: names and lost bear" % id)
		for slot: String in SLOTS:
			check(EnvironmentMaterials.surface(slot, look) != null, "%s: has a %s surface" % [id, slot])


func test_every_piece_in_every_layout_exists() -> void:
	for id: String in IDS:
		var look: EnvironmentLook = _look(id)
		for layout: EnvironmentLayout in [look.scenery, look.town, look.city]:
			if layout == null:
				check_eq(id, "blue", "only the first site keeps the game's own land")
				continue
			check_eq(layout.pieces.size(), layout.at.size(), "%s: a place for every piece" % id)
			var tried: Dictionary[String, bool] = {}
			for piece: String in layout.pieces:
				if tried.has(piece):
					continue
				tried[piece] = true
				var made: Node3D = EnvironmentSet.make_piece(piece, look)
				check(made != null, "%s: %s has a model" % [id, piece])
				if made != null:
					made.free()


func test_lost_cities_are_different_places() -> void:
	# Avery: not the same city in five colours. Lamps and carts may be shared,
	# but every city has its own ground, landmark and buildings.
	var landmarks: Dictionary[String, String] = {"blue": "harbor_hall", "green": "great_tree",
		"amber": "step_temple", "red": "fortress_keep", "pink": "rose_palace"}
	for id: String in IDS:
		var own: Dictionary[String, bool] = {}
		for piece: String in _look(id).city.pieces:
			for other: String in IDS:
				if piece.begins_with("kit/%s_" % other):
					check_eq(other, id, "%s stands only in its own city" % piece)
					own[piece] = true
		check(own.size() >= 5, "%s: %d pieces of its own" % [id, own.size()])
		check(own.has("kit/%s_%s" % [id, landmarks[id]]), "%s: has its landmark" % id)
		check(own.has("kit/%s_ground" % id), "%s: has its own ground" % id)


func test_lost_cities_can_be_abandoned_or_lit() -> void:
	for id: String in IDS:
		var look: EnvironmentLook = _look(id)
		var folk: int = 0
		for piece: String in look.city.pieces:
			folk += 1 if piece.begins_with("bears/") else 0
		check_eq(folk, 0, "%s: nobody but the lost bear in the dark city" % id)
		check_eq(look.city.pieces.count("lost_bear"), 1, "%s: one lost bear" % id)
		check(not look.city.lamps.is_empty(), "%s: has lamps to light" % id)
		var city: EnvironmentSet = EnvironmentSet.new()
		_made.append(city)
		city.is_lit = false
		tree.root.add_child(city)
		city.build(look.city, look)
		check_eq(_lamps_on(city), 0, "%s: dark when first found" % id)
		city.set_lit(true)
		check_eq(_lamps_on(city), look.city.lamps.size(), "%s: every lamp lights up" % id)


func _lamps_on(city: EnvironmentSet) -> int:
	var on: int = 0
	for child: Node in city.get_children():
		if child is OmniLight3D and (child as OmniLight3D).visible:
			on += 1
	return on
