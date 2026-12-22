class_name VillageLamps
## Where Bearville's lampposts stand (Avery: spread out naturally, not in one
## line): a few along the street and around the square, then one beside every
## few buildings, off to a side of its door. Never in front of a door, on the
## bear's paths, against a wall, near another lamppost or on an upgrade's
## prop, also not where a later building will stand. The same spots on every
## PC and after every load. Pure math, no nodes.

## Seed for the small shifts that keep the lampposts from looking lined up.
const SEED: int = 4107
## Tries to find room for one lamppost.
const TRIES: int = 150


## Every lamppost of the finished town: {"pos": Vector3 (world, on the snow),
## "after": int}. It goes up once building number `after` is finished (-1 =
## from the start). `taken` = ground of other props: x, z (world) and radius.
static func plan(layout: VillageLayout, config: VillageConfig, taken: Array[Vector3]) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var out: Array[Dictionary] = []
	var town: Town = Town.new(layout, config, taken)
	for i: int in config.first_lamps:
		for attempt: int in TRIES:
			# Fan out from the street's mouth, alternating sides, to the far side of
			# the square; the harder it is to find room, the further it strays.
			var side: float = 1.0 if i % 2 == 0 else -1.0
			var stray: float = float(attempt) / TRIES
			var degrees: float = side * (24.0 + 140.0 * i / config.first_lamps) + rng.randf_range(-20.0, 20.0) * (1.0 + stray)
			var spot: Vector3 = layout.around_square(config.square_radius + rng.randf_range(0.5, 3.0 + 6.0 * stray), degrees)
			if town.has_room(spot, out):
				out.append({"pos": spot, "after": -1})
				break
	for index: int in config.plan.size():
		if index % config.lamp_every != config.lamp_every - 1:
			continue
		var reach: float = VillageBuildings.footprint(config.plan[index])
		for attempt: int in TRIES:
			# Beside the front of the building, left or right of the door.
			var turn: float = rng.randf_range(0.7, 2.4) * (1.0 if rng.randf() < 0.5 else -1.0)
			var facing: float = town.facings[index] + turn
			var away: float = reach + config.lamp_wall_gap + rng.randf_range(0.1, 1.8)
			var spot: Vector3 = town.plots[index] + Vector3(sin(facing), 0.0, cos(facing)) * away
			if town.has_room(spot, out):
				out.append({"pos": spot, "after": index})
				break
	return out


## What the lampposts keep clear of, worked out once (finding a plot walks
## the pit's rim, which is slow).
class Town:
	var plots: Array[Vector3] = []
	var facings: Array[float] = []
	var _reaches: Array[float] = []
	var _taken: Array[Vector3] = []
	var _lines: Array[PackedVector3Array] = []  # from, to: the bear's paths
	var _doors: Array[PackedVector3Array] = []  # from, to: straight out of each door
	var _config: VillageConfig = null


	func _init(layout: VillageLayout, config: VillageConfig, taken: Array[Vector3]) -> void:
		_config = config
		_taken = taken
		for i: int in config.plan.size():
			var plot: Vector3 = layout.plot(i)
			var facing: float = layout.plot_facing(i)
			var reach: float = VillageBuildings.footprint(config.plan[i]) + config.lamp_wall_gap
			plots.append(plot)
			facings.append(facing)
			_reaches.append(reach)
			if not config.plan[i] in [&"fire_pit", &"town_square"]:
				_doors.append(PackedVector3Array([plot, plot + Vector3(sin(facing), 0.0, cos(facing)) * (reach + 1.4)]))
			var path: PackedVector3Array = layout.path_to_plot(i)
			for k: int in path.size() - 1:
				_lines.append(PackedVector3Array([path[k], path[k + 1]]))


	## True if a lamppost at `spot` keeps clear of buildings and their doors,
	## paths, props and the lampposts in `lamps`.
	func has_room(spot: Vector3, lamps: Array[Dictionary]) -> bool:
		for lamp: Dictionary in lamps:
			if spot.distance_to(lamp["pos"] as Vector3) < _config.lamp_spacing:
				return false
		for circle: Vector3 in _taken:
			if Vector2(spot.x - circle.x, spot.z - circle.y).length() < circle.z + _config.lamp_wall_gap:
				return false
		for i: int in plots.size():
			if spot.distance_to(plots[i]) < _reaches[i]:
				return false
		return _is_off(spot, _doors, _config.lamp_path_gap + 0.4) and _is_off(spot, _lines, _config.lamp_path_gap)


	func _is_off(spot: Vector3, lines: Array[PackedVector3Array], gap: float) -> bool:
		for line: PackedVector3Array in lines:
			if spot.distance_to(Geometry3D.get_closest_point_to_segment(spot, line[0], line[1])) < gap:
				return false
		return true
