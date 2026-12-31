class_name CaveLayout
## Decides where the hidden caves of a pit are and what shape they have, from
## the pit's seed. Every PC runs it with the same seed and gets the same caves,
## so nothing about them is sent over the network except which chests are open.
## A cave is a chain of overlapping round rooms with a flat floor, inside one
## layer, away from the finds, the mounds, the camp and the rim.
## Pure functions. Must NOT create nodes or carve.

## Mixed into the seed so caves don't change the finds' random numbers.
const SALT: int = 0xCA7E


## One entry per cave: {"rooms": Array[Vector4] (x, y, z = centre, w = radius;
## pit space), "floor": float (pit-space height of the flat floor),
## "box": AABB, "layer": int, "chest": Vector3 (where the chest stands)}.
## `taken`: boxes to keep clear of (finds, mound columns, the camp column).
static func place(config: CaveConfig, pit: PitConfig, seed: int, taken: Array[AABB]) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed ^ SALT
	var caves: Array[Dictionary] = []
	var blocked: Array[AABB] = taken.duplicate()
	var usable: float = PitOutline.area(pit) - pit.camp_rect().get_area()
	for index: int in range(config.first_layer, pit.layers.size()):
		var layer: PitLayer = pit.layers[index]
		var top: float = pit.layer_top(index)
		var count: int = maxi(1, roundi(usable / (config.cave_spacing * config.cave_spacing)))
		for i: int in count:
			var cave: Dictionary = _try_place(config, pit, rng, top - layer.thickness, top, blocked, false)
			if cave.is_empty():  # crowded layer (many finds): a small cave squeezes in
				cave = _try_place(config, pit, rng, top - layer.thickness, top, blocked, true)
			if cave.is_empty():
				Log.warn(&"caves", "No room for a cave in %s" % layer.display_name)
				continue
			cave["layer"] = index
			caves.append(cave)
			blocked.append(cave["box"])
	return caves


## Signed distance (m) from pit-space point `p` to the cave's air: negative
## inside. A true distance (changes at most 1 m per metre), as
## PitVolume.subtract_shape needs.
static func distance(cave: Dictionary, p: Vector3) -> float:
	var d: float = INF
	var rooms: Array = cave["rooms"]
	for room: Vector4 in rooms:
		d = minf(d, p.distance_to(Vector3(room.x, room.y, room.z)) - room.w)
	var floor_y: float = cave["floor"]
	return maxf(d, floor_y - p.y)


## Half the size of the box to cut for the cave: its own box plus `margin`, the
## distance over which the ice around it changes too (PitVolume.clamp_limit).
static func half_size(cave: Dictionary, margin: float) -> Vector3:
	var box: AABB = cave["box"]
	return box.size * 0.5 + Vector3.ONE * margin


static func _try_place(config: CaveConfig, pit: PitConfig, rng: RandomNumberGenerator, bottom: float, top: float,
		blocked: Array[AABB], small: bool) -> Dictionary:
	# Thin layers (Firn is 4 m) get smaller rooms so the cave fits inside.
	var r_max: float = minf(config.room_radius.y, (top - bottom - 1.0) / 1.9)
	var radii: Vector2 = Vector2(minf(config.room_radius.x, r_max), r_max)
	var rooms_max: int = config.room_count.y
	var gap: float = config.gap
	if small:
		radii = Vector2(radii.x, radii.x)
		rooms_max = config.room_count.x
		gap *= 0.5
	for attempt: int in config.placement_tries:
		var start: Vector3 = Vector3(rng.randf_range(0.0, pit.size_xz.x),
				rng.randf_range(bottom + 0.5 + r_max * config.floor_depth, top - 0.5 - r_max),
				rng.randf_range(0.0, pit.size_xz.y))
		var rooms: Array[Vector4] = _rooms(config, rng, start, radii, rooms_max)
		var floor_y: float = start.y - rooms[0].w * config.floor_depth
		var box: AABB = _box(rooms, floor_y)
		if box.position.y < bottom + 0.2 or box.end.y > top - 0.2:
			continue  # keep inside its layer
		if not PitOutline.encloses(pit, Rect2(box.position.x, box.position.z, box.size.x, box.size.z), gap + 0.6,
				pit.rim_scale(box.end.y)):
			continue
		var free: bool = true
		for other: AABB in blocked:
			if box.grow(gap).intersects(other):
				free = false
				break
		if free:
			return {"rooms": rooms, "floor": floor_y, "box": box, "chest": Vector3(start.x, floor_y, start.z)}
	return {}


# A chain of round rooms wandering sideways from `start`.
static func _rooms(config: CaveConfig, rng: RandomNumberGenerator, start: Vector3, radii: Vector2,
		rooms_max: int) -> Array[Vector4]:
	var rooms: Array[Vector4] = [Vector4(start.x, start.y, start.z, rng.randf_range(radii.x, radii.y))]
	var heading: float = rng.randf_range(0.0, TAU)
	for i: int in rng.randi_range(mini(config.room_count.x, rooms_max), rooms_max) - 1:
		var last: Vector4 = rooms[rooms.size() - 1]
		heading += rng.randf_range(-0.9, 0.9)
		var step: float = last.w * config.room_step
		rooms.append(Vector4(last.x + cos(heading) * step, last.y + rng.randf_range(-0.15, 0.15),
				last.z + sin(heading) * step, rng.randf_range(radii.x, radii.y)))
	return rooms


static func _box(rooms: Array[Vector4], floor_y: float) -> AABB:
	var box: AABB = AABB(Vector3(rooms[0].x, rooms[0].y, rooms[0].z), Vector3.ZERO)
	for room: Vector4 in rooms:
		box = box.merge(AABB(Vector3(room.x, room.y, room.z) - Vector3.ONE * room.w, Vector3.ONE * room.w * 2.0))
	box.size.y = box.end.y - floor_y
	box.position.y = floor_y
	return box
