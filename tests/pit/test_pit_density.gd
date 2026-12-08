extends TestCase
## Find spacing (Avery: about one small find every 8 m near the top, sparser
## and bigger lower down), pit sizes, and the giant final find slot.

const CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")




func _per_layer(layout: Array[Dictionary]) -> PackedInt32Array:
	var counts: PackedInt32Array = PackedInt32Array()
	counts.resize(CONFIG.layers.size())
	for entry: Dictionary in layout:
		var mound: int = entry["mound"]
		var layer: int = entry["layer"]
		if mound < 0:
			counts[layer] += 1
	return counts


func test_more_finds_near_the_top_fewer_deeper() -> void:
	for seed: int in [1, 4242, 99999]:
		var counts: PackedInt32Array = _per_layer(PitLayout.place(CONFIG, seed))
		Log.info(&"debug", "seed %d finds per layer: %s" % [seed, counts])
		check(counts[0] >= 12, "seed %d: top layer has a find about every 8 m (%d)" % [seed, counts[0]])
		for i: int in range(1, counts.size()):
			check(counts[i] <= counts[i - 1], "seed %d: layer %d has no more finds than the one above (%s)" % [seed, i + 1, counts])
		check(counts[counts.size() - 1] >= 1, "seed %d: the bottom layer still has a find" % seed)


func test_every_wanted_find_fits() -> void:
	var usable: float = PitOutline.area(CONFIG) - CONFIG.camp_rect().get_area()
	var wanted: int = 0
	for layer: PitLayer in CONFIG.layers:
		wanted += PitLayout.find_count(layer, usable)
	var layout: Array[Dictionary] = PitLayout.place(CONFIG, 4242)
	check_eq(layout.size(), wanted + CONFIG.mound_count, "every find found room")


func test_top_layer_finds_spread_out() -> void:
	var layout: Array[Dictionary] = PitLayout.place(CONFIG, 4242)
	var min_gap: float = CONFIG.layers[0].find_spacing * CONFIG.find_spread - 0.01
	var tops: Array[Vector2] = []
	for entry: Dictionary in layout:
		var mound: int = entry["mound"]
		var layer: int = entry["layer"]
		if mound < 0 and layer == 0:
			var c: Vector3 = (entry["box"] as AABB).get_center()
			tops.append(Vector2(c.x, c.z))
	for i: int in tops.size():
		for j: int in range(i + 1, tops.size()):
			check(tops[i].distance_to(tops[j]) >= min_gap, "top finds %d and %d are %.1f m apart" % [i, j, tops[i].distance_to(tops[j])])


func test_sizes_scale_the_pit_and_its_finds() -> void:
	# A const preload is read-only, so work on a copy (the game's PitService
	# holds the config in a plain variable).
	var config: PitConfig = CONFIG.duplicate() as PitConfig
	var totals: Array[int] = []
	for i: int in config.sizes.size():
		config.use_size(i)
		var name: String = config.sizes[i].display_name
		check_eq(config.size_index, i, "%s: size picked" % name)
		check(config.camp_center == config.size_xz * 0.5, "%s: camp in the middle" % name)
		check(PitOutline.radius_range(config).y * 2.0 < config.size_xz.x, "%s: rim inside the grid" % name)
		totals.append(PitLayout.place(config, 7).size())
	Log.info(&"debug", "finds per size: %s" % [totals])
	check(totals[0] < totals[1] and totals[1] < totals[2], "bigger pits hold more finds %s" % [totals])


func test_final_find_goes_to_the_bottom() -> void:
	var config: PitConfig = CONFIG.duplicate() as PitConfig
	config.final_finds = [load("res://data/specimens/woolly_mammoth.tres") as SpecimenDefinition]
	var layout: Array[Dictionary] = PitLayout.place(config, 4242)
	var finals: Array[Dictionary] = []
	finals.assign(layout.filter(func(e: Dictionary) -> bool: return e.get("final", false)))
	check_eq(finals.size(), 1, "one final find")
	if finals.size() == 1:
		var layer: int = finals[0]["layer"]
		check_eq(layer, config.layers.size() - 1, "in the bottom layer")
