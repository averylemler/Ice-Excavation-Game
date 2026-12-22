class_name VillageLayout
## Where Bearville sits: a small town on the snow past the pit rim, in
## VillageConfig.direction_degrees from the camp. A paved town square with a
## fire pit in the middle, special buildings at their own spots
## (special_spots), and homes in rings around the square, leaving a street
## toward the camp where the bear walks in from its stand at the pit's edge.
## Also the town pole, the stand, and the bear's walking paths. World space (the
## camp centre is the origin, the snow is at y = 0). Read from the pit's
## config each time, so it follows the pit size. Pure math, no nodes.

## Clear snow (m) kept between any building and the pit rim.
const RIM_CLEARANCE: float = 2.5
## Spots closer than this (degrees) to a special building in the same ring stay empty.
const SPECIAL_GAP_DEGREES: float = 30.0
## How far in front of a building the bear stands to build it (m past its footprint).
const BUILD_STANDOFF: float = 0.8

var _village: VillageConfig
var _pit: PitConfig
var _dir: Vector2  # camp -> town
var _rim: float  # distance from the camp to the rim along _dir
var _centre: Vector2  # middle of the town square (world xz)
var _spots: Array[Vector2] = []  # (radius, degrees) of each building, in plan order


func _init(village: VillageConfig, pit: PitConfig) -> void:
	_village = village
	_pit = pit
	_dir = Vector2.from_angle(deg_to_rad(village.direction_degrees))
	_rim = _rim_distance(_dir)
	_centre = _dir * (_rim + village.centre_past_rim)
	_assign_spots()


## World position (y = 0) of building number `index` (build order).
func plot(index: int) -> Vector3:
	var p: Vector2 = _at(_spot(index))
	# Never let a building sit near the rim, even where the rim bulges out.
	var push: float = _rim_distance(p.normalized()) + RIM_CLEARANCE - p.length()
	if push > 0.0:
		p += p.normalized() * push
	return Vector3(p.x, 0.0, p.y)


## Angle (radians, for rotation.y) that makes building `index` face the
## middle of the square (or, for the square itself, the street).
func plot_facing(index: int) -> float:
	var p: Vector3 = plot(index)
	var target: Vector2 = _centre if _spot(index).x > 0.1 else _centre - _dir
	return atan2(target.x - p.x, target.y - p.z)


## Middle of the town square (for the sign and the debug teleport).
func centre() -> Vector3:
	return Vector3(_centre.x, 0.0, _centre.y)


## World point `radius` metres from the middle of the square, `degrees` round
## it from the street (0 = toward the camp).
func around_square(radius: float, degrees: float) -> Vector3:
	return _world(Vector2(radius, degrees))


## World point for `local` in the square's own space (VillageView.looks_anchor:
## +z toward the camp).
func from_square(local: Vector3) -> Vector3:
	return centre() + Basis(Vector3.UP, atan2(-_dir.x, -_dir.y)) * local


## Number of home spots around the square (tests, debug).
func home_spot_count() -> int:
	return _home_spots().size()


## The top of the town pole (world).
func village_pole_top() -> Vector3:
	var p: Vector2 = _dir * (_rim + _village.village_pole_past_rim)
	return Vector3(p.x, _village.village_pole_height, p.y)


## The bear's stand at the pit's edge (world, on the snow): past the rim, to
## the right of the town as you face it from the pit (Avery).
func stand() -> Vector3:
	var right: Vector2 = Vector2(-_dir.y, _dir.x)
	var side: Vector2 = (_dir * _rim + right * _village.stand_right_of_town).normalized()
	var p: Vector2 = side * (_rim_distance(side) + _village.stand_past_rim)
	return Vector3(p.x, 0.0, p.y)


## The way the bear walks on the snow from `home` (behind the stand) to the
## foot of the town pole, keeping stand_past_rim outside the rim (world points).
func stand_path(home: Vector3) -> PackedVector3Array:
	var pole: Vector3 = village_pole_top()
	var foot: Vector2 = Vector2(pole.x, pole.z)
	var from: Vector2 = Vector2(home.x, home.z)
	var path: PackedVector3Array = PackedVector3Array([home])
	var steps: int = maxi(1, ceili(from.distance_to(foot) / 5.0))
	for i: int in range(1, steps):
		var dir: Vector2 = from.lerp(foot, float(i) / steps).normalized()
		var p: Vector2 = dir * (_rim_distance(dir) + _village.stand_past_rim)
		path.append(Vector3(p.x, 0.0, p.y))
	path.append(Vector3(foot.x, 0.0, foot.y))
	return path


## Walking path on the snow from the foot of the town pole to the spot in
## front of building `index` (world points, first = pole foot). Goes up the
## street to the square, then straight to an inner building, or around
## between the rings to an outer one.
func path_to_plot(index: int) -> PackedVector3Array:
	var pole: Vector3 = village_pole_top()
	var path: PackedVector3Array = PackedVector3Array([Vector3(pole.x, 0.0, pole.z)])
	var spot: Vector2 = _spot(index)
	var standoff: float = VillageBuildings.footprint(_kind(index)) + BUILD_STANDOFF
	var edge: float = _village.square_radius + 0.5
	path.append(_world(Vector2(edge, 0.0)))  # top of the street
	if spot.x < 0.1:  # the fire pit or the square: build from the street side
		path.append(_world(Vector2(minf(standoff, edge), 0.0)))
		return path
	var inner: float = _ring_radius(0)
	if spot.x <= inner + 0.1:  # inner ring: straight across the square
		path.append(_world(Vector2(edge, spot.y)))
		path.append(_world(Vector2(spot.x - standoff, spot.y)))
		return path
	# Outer ring: back down the street gap, around between the rings, then in.
	var between: float = (inner + spot.x) * 0.5
	path.append(_world(Vector2(between, 0.0)))
	var turn: float = _wrap(spot.y)
	var steps: int = maxi(2, int(absf(turn) / 20.0))
	for i: int in range(1, steps + 1):
		path.append(_world(Vector2(between, turn * float(i) / steps)))
	path.append(_world(Vector2(spot.x - standoff, spot.y)))
	return path


## Where the bear artist's sculpture number `index` stands (world): in pairs
## along both sides of the street from the square toward the camp, facing it.
func street_spot(index: int) -> Transform3D:
	var side: float = -1.0 if index % 2 == 0 else 1.0
	var right: Vector2 = Vector2(-_dir.y, _dir.x) * side
	var along: float = _village.square_radius + 3.0 + _village.street_spacing * floorf(index / 2.0)
	var p: Vector2 = _centre - _dir * along + right * _village.street_side
	return Transform3D(Basis(Vector3.UP, atan2(-right.x, -right.y)), Vector3(p.x, 0.0, p.y))


## Distance from the camp centre to the rim along the town direction.
func rim_distance() -> float:
	return _rim


func _kind(index: int) -> StringName:
	var plan: Array[StringName] = _village.plan
	return plan[index] if index >= 0 and index < plan.size() else &"igloo"


func _spot(index: int) -> Vector2:
	return _spots[index] if index >= 0 and index < _spots.size() else Vector2(_ring_radius(0), 90.0)


# Specials get their own spots; homes take the free ring spots in order
# (inner ring first, nearest the street first).
func _assign_spots() -> void:
	_spots.clear()
	var homes: Array[Vector2] = _home_spots()
	var next_home: int = 0
	for kind: StringName in _village.plan:
		if _village.special_spots.has(kind):
			_spots.append(_village.special_spots[kind])
		else:
			var outer: float = _ring_radius(_village.ring_radii.size() - 1) + 5.5
			_spots.append(homes[next_home] if next_home < homes.size() else Vector2(outer, 90.0 + 25.0 * next_home))
			next_home += 1


func _home_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for ring: int in _village.ring_radii.size():
		var radius: float = _village.ring_radii[ring]
		var count: int = _village.ring_spots[ring] if ring < _village.ring_spots.size() else 8
		var spots: Array[Vector2] = []
		for k: int in count:
			var degrees: float = _wrap(360.0 * float(k) / count + (180.0 / count if ring % 2 == 1 else 0.0))
			if absf(degrees) < _village.street_half_angle or _near_special(radius, degrees):
				continue  # the street, or room for a special building
			spots.append(Vector2(radius, degrees))
		spots.sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return absf(a.y) < absf(b.y) if absf(absf(a.y) - absf(b.y)) > 0.1 else a.y > b.y)
		out.append_array(spots)
	return out


func _near_special(radius: float, degrees: float) -> bool:
	for kind: StringName in _village.special_spots:
		var s: Vector2 = _village.special_spots[kind]
		if absf(s.x - radius) < 1.6 and absf(_wrap(s.y - degrees)) < SPECIAL_GAP_DEGREES:
			return true
	return false


func _ring_radius(ring: int) -> float:
	return _village.ring_radii[ring] if ring >= 0 and ring < _village.ring_radii.size() else 8.0


# (radius, degrees) around the square -> world xz. 0 degrees points at the camp.
func _at(spot: Vector2) -> Vector2:
	return _centre + (-_dir).rotated(deg_to_rad(spot.y)) * spot.x


func _world(spot: Vector2) -> Vector3:
	var p: Vector2 = _at(spot)
	return Vector3(p.x, 0.0, p.y)


static func _wrap(degrees: float) -> float:
	return wrapf(degrees, -180.0, 180.0)


# Distance from the camp centre to the rim in direction `dir` (world xz).
func _rim_distance(dir: Vector2) -> float:
	var pit_centre: Vector2 = PitOutline.centre(_pit) - _pit.camp_center  # pit centre seen from the camp
	var d: float = 0.0
	while d < 200.0:  # walk outwards until outside the (irregular) rim
		var p: Vector2 = dir * d - pit_centre
		if p.length() > PitOutline.radius_at(_pit, p.angle()):
			return d
		d += 0.25
	return 0.0
