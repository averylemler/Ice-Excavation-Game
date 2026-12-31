class_name PitLayout
## Decides which finds are buried in a new pit and where, from one number (the
## pit's seed). Every PC runs this with the same seed and gets the same pit, so
## only the seed is saved and sent over the network.
## Which kinds go in which layer is PitFindPlan's job (about half of the
## kinds per pit, the ones the team hasn't collected yet first). Each layer
## gets about one find per find_spacing x find_spacing m of pit (PitLayer;
## small common finds near the top, big rare ones deep down, wider spacing
## deeper), and this places each one fully
## inside its layer and the round rim (wider deeper down), away from the walls,
## the camp and the other finds. The giant final find is not in the ice: it
## stands in the chamber under the pit (final_find(), PitChamber).
## Pure function. Must NOT create nodes or carve.

## Mixed into the seed for picking the final find, so it doesn't change the
## other finds' random numbers.
const FINAL_SALT: int = 0x51CE


## Returns one entry per find: {"definition": SpecimenDefinition,
## "box": AABB (pit-space space reserved for it), "layer": int,
## "mound": int (index into PitMounds.place, or -1)}. Mound finds come first,
## then the layers. wanted: ids of kinds the team has not collected yet (they
## are picked and placed first; empty = no preference).
static func place(config: PitConfig, seed: int, wanted: PackedStringArray = PackedStringArray()) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var placed: Array[Dictionary] = []
	var taken: Array[AABB] = [_camp_box(config)]
	var mounds: Array[AABB] = PitMounds.place(config, seed)
	var want: Dictionary = {}
	for id: String in wanted:
		want[StringName(id)] = true
	var chosen: Dictionary = {}
	var mound_defs: Array[SpecimenDefinition] = PitFindPlan.mound_picks(config, mounds.size(), want, chosen, rng)
	var usable: float = PitOutline.area(config) - config.camp_rect().get_area()
	var picks: Array = []  # per layer, picked deepest first (PitFindPlan)
	picks.resize(config.layers.size())
	for index: int in range(config.layers.size() - 1, -1, -1):
		picks[index] = PitFindPlan.layer_picks(config, config.layers[index], usable, want, chosen, rng)
	for i: int in mound_defs.size():
		var def: SpecimenDefinition = mound_defs[i]
		var box: AABB = PitMounds.find_box(mounds[i], config.depth(), def.block_size * config.find_box_scale)
		taken.append(box)
		placed.append({"definition": def, "box": box, "layer": 0, "mound": i})
	# Layer finds keep clear of every mound, all the way down (a find just
	# beside a mound looked like the mound's own find sitting off to one side).
	for mound: AABB in mounds:
		var column: AABB = AABB(Vector3(mound.position.x, -1.0, mound.position.z),
				Vector3(mound.size.x, config.depth() + 2.0, mound.size.z))
		taken.append(column.grow(config.mound_clearance))
	for index: int in config.layers.size():
		var layer: PitLayer = config.layers[index]
		var bottom: float = config.layer_top(index) - layer.thickness
		var spread: float = layer.find_spacing * config.find_spread
		var mine: Array[AABB] = []
		var layer_defs: Array[SpecimenDefinition] = picks[index]
		for def: SpecimenDefinition in layer_defs:
			var box: AABB = _find_spot(config, def.block_size * config.find_box_scale, bottom, bottom + layer.thickness,
					taken, rng, mine, spread)
			if box.size == Vector3.ZERO and spread > 0.0:  # crowded: any free spot will do
				box = _find_spot(config, def.block_size * config.find_box_scale, bottom, bottom + layer.thickness, taken, rng)
			if box.size == Vector3.ZERO:
				Log.warn(&"pit", "No room for %s in %s" % [def.id, layer.display_name])
				continue
			taken.append(box)
			mine.append(box)
			placed.append({"definition": def, "box": box, "layer": index, "mound": -1})
	return placed


## The giant final find standing in this pit's chamber: the one with id
## `chosen` (picked by the expedition), else picked by the seed; null if the
## config has none.
static func final_find(config: PitConfig, seed: int, chosen: StringName = &"") -> SpecimenDefinition:
	if config.final_finds.is_empty():
		return null
	for def: SpecimenDefinition in config.final_finds:
		if def.id == chosen or (chosen != &"" and def.replaces == chosen):
			return def
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed ^ FINAL_SALT
	return config.final_finds[rng.randi_range(0, config.final_finds.size() - 1)]


## How many finds a layer gets in a pit with `usable` m2 of ice around camp.
static func find_count(layer: PitLayer, usable: float) -> int:
	if layer.find_spacing <= 0.0:
		return layer.find_count
	return maxi(1, roundi(usable / (layer.find_spacing * layer.find_spacing)))


static func _find_spot(config: PitConfig, size: Vector3, bottom: float, top: float,
		taken: Array[AABB], rng: RandomNumberGenerator, near: Array[AABB] = [], spread: float = 0.0) -> AABB:
	var gap: float = config.find_gap
	var lo: Vector3 = Vector3(gap, bottom + gap, gap)
	var hi: Vector3 = Vector3(config.size_xz.x, top, config.size_xz.y) - size - Vector3.ONE * gap
	if hi.x < lo.x or hi.y < lo.y or hi.z < lo.z:
		return AABB()
	for attempt: int in config.placement_tries:
		var at: Vector3 = Vector3(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y), rng.randf_range(lo.z, hi.z))
		var box: AABB = AABB(at, size)
		if not PitOutline.encloses(config, Rect2(at.x, at.z, size.x, size.z), gap + 0.3,
				config.rim_scale(at.y + size.y)):
			continue  # outside the round rim (narrowest at the box's top)
		var free: bool = true
		var centre: Vector2 = Vector2(at.x + size.x * 0.5, at.z + size.z * 0.5)
		for other: AABB in near:  # same layer: spread out across the pit
			var oc: Vector3 = other.get_center()
			if centre.distance_to(Vector2(oc.x, oc.z)) < spread:
				free = false
				break
		for other: AABB in taken:
			if not free:
				break
			if box.grow(gap).intersects(other):
				free = false
				break
		if free:
			return box
	return AABB()


# The camp and its posts, as a column from bedrock to the sky.
static func _camp_box(config: PitConfig) -> AABB:
	var r: Rect2 = config.camp_rect().grow(config.post_radius)
	return AABB(Vector3(r.position.x, -1.0, r.position.y), Vector3(r.size.x, config.depth() + 2.0, r.size.y))


## Deterministic Fisher-Yates shuffle (Array.shuffle() uses the global RNG).
static func shuffle(list: Array[SpecimenDefinition], rng: RandomNumberGenerator) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: SpecimenDefinition = list[i]
		list[i] = list[j]
		list[j] = tmp
