class_name VillageLayout
## Where the igloo village sits: rows of plots on the snow past the pit rim,
## in VillageConfig.direction_degrees from the camp, with an empty street down
## the middle for the bear. Also the zipline's two ends and the bear's walking
## path to each plot. World space (the camp centre is the origin, the snow is
## at y = 0). Read from the pit's config each time, so it follows the pit
## size. Pure math. Must NOT create nodes.

## Clear snow (m) kept between any plot and the pit rim.
const RIM_CLEARANCE: float = 2.5

var _village: VillageConfig
var _pit: PitConfig
var _dir: Vector2
var _angle: float
var _rim: float  # distance from the camp to the rim along the village direction


func _init(village: VillageConfig, pit: PitConfig) -> void:
	_village = village
	_pit = pit
	_angle = deg_to_rad(village.direction_degrees)
	_dir = Vector2.from_angle(_angle)
	_rim = _rim_distance(_dir)


## World position (y = 0) of plot number `index` (build order).
func plot(index: int) -> Vector3:
	var spot: Vector2 = _plot_spot(index)
	var lateral: float = spot.x
	var dist: float = spot.y
	var p: Vector2 = Vector2.from_angle(_angle + lateral / dist) * dist
	# Never let a plot sit near the rim, even where the rim bulges out.
	var push: float = _rim_distance(p.normalized()) + RIM_CLEARANCE - p.length()
	if push > 0.0:
		p += p.normalized() * push
	return Vector3(p.x, 0.0, p.y)


## Angle (radians, for rotation.y) that makes a building at `index` face the
## street.
func plot_facing(index: int) -> float:
	var p: Vector3 = plot(index)
	var front: Vector3 = _street_point(_plot_spot(index).y - _village.row_spacing * 0.5)
	return atan2(front.x - p.x, front.z - p.z)


## Centre of the village (for the sign and the debug teleport).
func centre() -> Vector3:
	return _street_point(_row_distance(1))


## Zipline end on the deck (top of the pole, world).
func deck_pole_top() -> Vector3:
	var at: Vector2 = _village.deck_pole_on_deck
	return Vector3(at.x, _pit.deck_height + _village.deck_pole_height, at.y)


## Zipline end in the village (top of the pole, world).
func village_pole_top() -> Vector3:
	var p: Vector3 = _street_point(_rim + _village.village_pole_past_rim)
	return p + Vector3.UP * _village.village_pole_height


## Point on the rope at t (0 = deck, 1 = village), sagging in the middle.
func rope_point(t: float) -> Vector3:
	return deck_pole_top().lerp(village_pole_top(), t) + Vector3.DOWN * _village.rope_sag * 4.0 * t * (1.0 - t)


## The bear's stand on the deck (world, on the deck boards).
func stand() -> Vector3:
	var at: Vector2 = _village.stand_on_deck
	return Vector3(at.x, _pit.deck_height, at.y)


## Walking path on the snow from the foot of the village pole to the spot in
## front of plot `index` (world points, first = pole foot).
func path_to_plot(index: int) -> PackedVector3Array:
	var pole: Vector3 = village_pole_top()
	var path: PackedVector3Array = PackedVector3Array([Vector3(pole.x, 0.0, pole.z)])
	var spot: Vector2 = _plot_spot(index)
	var front_dist: float = spot.y - _village.row_spacing * 0.5
	path.append(_street_point(front_dist))
	var steps: int = 4
	for i: int in range(1, steps + 1):
		var lateral: float = spot.x * float(i) / steps
		var p: Vector2 = Vector2.from_angle(_angle + lateral / front_dist) * front_dist
		path.append(Vector3(p.x, 0.0, p.y))
	return path


## Distance from the camp centre to the rim along the village direction.
func rim_distance() -> float:
	return _rim


# Lateral offset (m, + = left of the street) and distance from the camp of
# plot `index`. Rows fill from the street outwards, alternating sides.
func _plot_spot(index: int) -> Vector2:
	var row: int = 0
	var first: int = 0
	while index >= first + _row_plots(row):
		first += _row_plots(row)
		row += 1
	var in_row: int = index - first
	var side: float = 1.0 if in_row % 2 == 0 else -1.0
	var lateral: float = side * (_village.street_width * 0.5 + _village.plot_spacing * (0.5 + float(in_row >> 1)))
	return Vector2(lateral, _row_distance(row))


func _row_plots(row: int) -> int:
	return maxi(2, ((_village.first_row_plots >> 1) + row) * 2)


func _row_distance(row: int) -> float:
	return _rim + _village.first_row_past_rim + _village.row_spacing * row


func _street_point(dist: float) -> Vector3:
	return Vector3(_dir.x * dist, 0.0, _dir.y * dist)


# Distance from the camp centre to the rim in direction `dir` (world xz).
func _rim_distance(dir: Vector2) -> float:
	var centre: Vector2 = PitOutline.centre(_pit) - _pit.camp_center  # pit centre seen from the camp
	var best: float = 0.0
	# Walk outwards until outside the rim (the rim is irregular, so search).
	var d: float = 0.0
	while d < 200.0:
		var p: Vector2 = dir * d - centre
		if p.length() > PitOutline.radius_at(_pit, p.angle()):
			best = d
			break
		d += 0.25
	return best
