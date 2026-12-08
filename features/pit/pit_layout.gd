class_name PitLayout
## Decides which finds are buried in a new pit and where, from one number (the
## pit's seed). Every PC runs this with the same seed and gets the same pit, so
## only the seed is saved and sent over the network.
## Each layer gets about one find per find_spacing x find_spacing m of pit
## (PitLayer; small common finds near the top, big rare ones deep down, wider
## spacing deeper), and places each one fully
## inside its layer and the round rim, away from the walls, the camp and the other finds.
## Pure function. Must NOT create nodes or carve.


## Returns one entry per find: {"definition": SpecimenDefinition,
## "box": AABB (pit-space space reserved for it), "layer": int,
## "mound": int (index into PitMounds.place, or -1), "final": true for the giant
## final find}. Mound finds come first, then the final find, then the layers.
static func place(config: PitConfig, seed: int) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var placed: Array[Dictionary] = []
	var taken: Array[AABB] = [_camp_box(config)]
	var mounds: Array[AABB] = PitMounds.place(config, seed)
	var mound_pool: Array[SpecimenDefinition] = config.mound_find_pool.duplicate()
	for i: int in mounds.size():
		if mound_pool.is_empty():
			break
		var def: SpecimenDefinition = mound_pool[rng.randi_range(0, mound_pool.size() - 1)]
		var box: AABB = PitMounds.find_box(mounds[i], config.depth(), def.block_size * config.find_box_scale)
		taken.append(box)
		placed.append({"definition": def, "box": box, "layer": 0, "mound": i})
	# Layer finds keep clear of every mound, all the way down (a find just
	# beside a mound looked like the mound's own find sitting off to one side).
	for mound: AABB in mounds:
		var column: AABB = AABB(Vector3(mound.position.x, -1.0, mound.position.z),
				Vector3(mound.size.x, config.depth() + 2.0, mound.size.z))
		taken.append(column.grow(config.mound_clearance))
	_place_final(config, placed, taken, rng)
	var usable: float = PitOutline.area(config) - config.camp_rect().get_area()
	for index: int in config.layers.size():
		var layer: PitLayer = config.layers[index]
		var bottom: float = config.layer_top(index) - layer.thickness
		var spread: float = layer.find_spacing * config.find_spread
		var mine: Array[AABB] = []
		for def: SpecimenDefinition in _picks(layer, find_count(layer, usable), rng):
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


## How many finds a layer gets in a pit with `usable` m2 of ice around camp.
static func find_count(layer: PitLayer, usable: float) -> int:
	if layer.find_spacing <= 0.0:
		return layer.find_count
	return maxi(1, roundi(usable / (layer.find_spacing * layer.find_spacing)))


# `count` finds from the layer's pool: shuffled, and reshuffled when the pool
# runs out (so a kind can come up again in a big pit).
static func _picks(layer: PitLayer, count: int, rng: RandomNumberGenerator) -> Array[SpecimenDefinition]:
	var out: Array[SpecimenDefinition] = []
	if layer.find_pool.is_empty():
		return out
	var pool: Array[SpecimenDefinition] = []
	while out.size() < count:
		if pool.is_empty():
			pool = layer.find_pool.duplicate()
			_shuffle(pool, rng)
		out.append(pool.pop_back())
	return out


# One giant final find (picked by the seed) at the bottom of the last layer.
static func _place_final(config: PitConfig, placed: Array[Dictionary], taken: Array[AABB],
		rng: RandomNumberGenerator) -> void:
	if config.final_finds.is_empty() or config.layers.is_empty():
		return
	var def: SpecimenDefinition = config.final_finds[rng.randi_range(0, config.final_finds.size() - 1)]
	var last: int = config.layers.size() - 1
	var bottom: float = config.layer_top(last) - config.layers[last].thickness
	var box: AABB = _find_spot(config, def.block_size * config.find_box_scale, bottom, config.layer_top(last), taken, rng)
	if box.size == Vector3.ZERO:
		Log.warn(&"pit", "No room for the final find %s" % def.id)
		return
	taken.append(box)
	placed.append({"definition": def, "box": box, "layer": last, "mound": -1, "final": true})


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
		if not PitOutline.encloses(config, Rect2(at.x, at.z, size.x, size.z), gap + 0.3):
			continue  # outside the round rim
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


# Deterministic Fisher-Yates shuffle (Array.shuffle() uses the global RNG).
static func _shuffle(list: Array[SpecimenDefinition], rng: RandomNumberGenerator) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: SpecimenDefinition = list[i]
		list[i] = list[j]
		list[j] = tmp
