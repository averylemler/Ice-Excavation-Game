extends TestCase
## Find spacing (Avery: about one small find every 8 m near the top, sparser
## and bigger lower down), pit sizes, and the giant final find slot.

const CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")
## Each kind is buried once per pit, so filling every spot needs Avery's
## planned ~150 kinds; these tests use stand-ins until the catalog has them.
const KINDS: int = 150

var _full: PitConfig = null


# The pit config with KINDS kinds (built once per test).
func _kinds() -> PitConfig:
	if _full == null:
		_full = PitKindsFixture.with_kinds(CONFIG, KINDS)
	return _full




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
		var counts: PackedInt32Array = _per_layer(PitLayout.place(_kinds(), seed))
		Log.info(&"debug", "seed %d finds per layer: %s" % [seed, counts])
		check(counts[0] >= 12, "seed %d: top layer has a find about every 8 m (%d)" % [seed, counts[0]])
		for i: int in range(1, counts.size()):
			check(counts[i] <= counts[i - 1], "seed %d: layer %d has no more finds than the one above (%s)" % [seed, i + 1, counts])
		check(counts[counts.size() - 1] >= 1, "seed %d: the bottom layer still has a find" % seed)


func test_every_wanted_find_fits() -> void:
	# Each layer is planned min(spots, kind cap) finds (PitFindPlan); with
	# KINDS kinds the whole-pit cap doesn't bind, so every planned find must
	# be placed. (Counted from the same config the layout uses: _kinds()
	# switches to the current pit size and has more kinds per layer.)
	var config: PitConfig = _kinds()
	var usable: float = PitOutline.area(config) - config.camp_rect().get_area()
	var wanted: int = config.mound_count
	for layer: PitLayer in config.layers:
		wanted += mini(PitFindPlan.layer_spots(config, layer, usable), PitFindPlan.layer_kind_cap(config, layer))
	check(wanted <= PitFindPlan.pit_kind_cap(config), "the pit cap leaves room for every layer (%d)" % wanted)
	var layout: Array[Dictionary] = PitLayout.place(config, 4242)
	check_eq(layout.size(), wanted, "every find found room")


func test_top_layer_finds_spread_out() -> void:
	var layout: Array[Dictionary] = PitLayout.place(_kinds(), 4242)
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
	var config: PitConfig = PitKindsFixture.with_kinds(CONFIG, KINDS)
	var totals: Array[int] = []
	for i: int in config.sizes.size():
		config.use_size(i)
		var name: String = config.sizes[i].display_name
		check_eq(config.size_index, i, "%s: size picked" % name)
		check(config.camp_center == config.size_xz * 0.5, "%s: camp in the middle" % name)
		check(PitOutline.radius_range(config).y * config.rim_scale(0.0) * 2.0 + 1.0 < config.size_xz.x,
				"%s: the widened bottom rim stays inside the grid" % name)
		totals.append(PitLayout.place(config, 7).size())
	Log.info(&"debug", "finds per size: %s" % [totals])
	check(totals[0] < totals[1] and totals[1] < totals[2], "bigger pits hold more finds %s" % [totals])


func test_final_find_stands_in_the_chamber() -> void:
	# Giant final finds are not buried in the ice: one per pit, picked by the
	# seed, stands in the chamber under the pit (PitChamber).
	check(CONFIG.final_finds.size() == 5, "five final finds to pick from")
	var seen: Dictionary[StringName, bool] = {}
	for seed: int in range(1, 60):
		var def: SpecimenDefinition = PitLayout.final_find(CONFIG, seed)
		check(def != null and def.is_final, "seed %d: a final find" % seed)
		if def != null:
			seen[def.id] = true
	check(PitLayout.final_find(CONFIG, 77) == PitLayout.final_find(CONFIG, 77), "same seed, same final find")
	check(seen.size() == 5, "every final find comes up (%d of 5)" % seen.size())
	for entry: Dictionary in PitLayout.place(_kinds(), 4242):
		check(not (entry["definition"] as SpecimenDefinition).is_final, "no final find in the ice")


func test_surface_and_floor_sit_between_grid_rows() -> void:
	# A flat surface exactly on a grid row meshes with holes (seen while
	# making the pit deeper): keep both flat faces mid-cell.
	for value: float in [CONFIG.depth(), CONFIG.floor_y()]:
		var rows: float = value / CONFIG.cell_size
		check(absf(rows - roundf(rows)) > 0.2, "%.2f m is between grid rows (%.2f)" % [value, rows])
