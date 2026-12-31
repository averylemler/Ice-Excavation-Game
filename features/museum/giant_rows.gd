class_name GiantRows
extends RefCounted
## Where the giant finds stand in their hall, at real size (Avery: "I want
## them to be life-size"): on long low stands along both walls with a broad
## side to the middle aisle, the longest nearest the arch. Of an odd number,
## the deepest is the centrepiece in the round end and faces the arch.
## It starts from the average curve; settle() then fits it to the real one.
## Distances are hall space, measured from the giants' arch.
## Pure math but for measuring the models (FindModels.real_size).

## How far (m) a stand moves at a time while looking for room.
const SHIFT: float = 0.1

## One per giant: {"definition", "size": Vector3 (length, height, depth of its
## stand), "x": float (0 = the centrepiece), "at": float, "turn": float}.
var places: Array[Dictionary] = []
## Length the hall needs without its round end, and how far in the front of
## the centrepiece's stand is (m).
var length: float = 0.0
var centre_front: float = 0.0

var _config: MuseumConfig = null
var _centre: Dictionary = {}
var _half: float = 0.0  # half the hall's width
var _middle: float = INF  # radius the hall's middle line curves with


## Places `defs` in a hall `width` metres wide, whose pit-side wall curves
## with a radius of `tightest` metres at least.
func _init(config: MuseumConfig, defs: Array[SpecimenDefinition], width: float, tightest: float) -> void:
	_config = config
	_half = width * 0.5
	_middle = tightest / config.tightest_bend + config.wall_thickness + _half  # long things follow the average curve
	length = config.giant_least_length
	centre_front = length
	var centre: Dictionary = {}
	for def: SpecimenDefinition in defs:
		var size: Vector3 = shown(config, def)
		var along: bool = size.z > size.x  # long side front to back: stands sideways, front toward the arch
		places.append({"definition": def, "along": along,
				"size": stand_for(config, Vector3(size.z, size.y, size.x) if along else size)})
	places.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["size"] as Vector3).x > (b["size"] as Vector3).x)
	if places.size() % 2 == 1:
		centre = places[0]
		for place: Dictionary in places:
			if (place["size"] as Vector3).z > (centre["size"] as Vector3).z:
				centre = place
		places.erase(centre)
	_fill_rows()
	_centre = centre
	if not centre.is_empty():
		var size: Vector3 = centre["size"]
		if centre["along"]:
			centre["size"] = Vector3(size.z, size.y, size.x)  # its front faces the arch
		centre["x"] = 0.0
		centre["turn"] = 0.0
		places.append(centre)
	_place_centre()


## Moves the giants to where the real curve leaves room to walk round each of
## them (`start` = metres of main hall before the arch). False when the hall
## is too short for that: it is then a little longer, for a new `bend`.
func settle(bend: HallBend, start: float) -> bool:
	_place_centre()
	var outlines: Array[PackedVector2Array] = []
	for row: float in [1.0, -1.0]:
		var before: PackedVector2Array = PackedVector2Array()
		var at: float = _config.giant_first
		for place: Dictionary in places:
			if (place["x"] as float) * row <= 0.0:
				continue
			at += (place["size"] as Vector3).x * 0.5 * (0.7 if row < 0.0 else 0.5)
			while true:
				place["at"] = at
				var outline: PackedVector2Array = _outline(bend, start, place)
				if _gap(outline, before) >= _config.giant_aisle and _past_arch(bend, start, outline) >= _config.giant_first:
					before = outline
					break
				at += SHIFT
			outlines.append(before)
	var fits: bool = true
	var end: Transform3D = bend.frame(-start - length).affine_inverse()
	var centre: PackedVector2Array = _outline(bend, start, _centre) if not _centre.is_empty() else PackedVector2Array()
	for outline: PackedVector2Array in outlines:
		fits = fits and _gap(outline, centre) >= _config.giant_aisle
		for p: Vector2 in outline:
			var inside: Vector3 = end * Vector3(p.x, 0.0, p.y)
			fits = fits and (inside.z > 0.0 or inside.length() < _half - _config.giant_aisle)
	if not fits:
		length += SHIFT * 5.0
	return fits


## How big (m) a giant find is on show: its real size when it fits
## giant_room, else shrunk to giant_fit on its longest side.
static func shown(config: MuseumConfig, def: SpecimenDefinition) -> Vector3:
	var real: Vector3 = FindModels.real_size(def)
	var room: Vector3 = config.giant_room
	if maxf(real.x, real.z) <= room.x and real.y <= room.y and minf(real.x, real.z) <= room.z:
		return real
	return real * (config.giant_fit / maxf(real.x, maxf(real.y, real.z)))


## How a stand at `x` is turned (rotation.y): toward the middle, or the arch.
static func facing(x: float) -> float:
	return 0.0 if is_zero_approx(x) else PI * 0.5 * -signf(x)


## Length, height and depth (m) of the low stand under something this big.
static func stand_for(config: MuseumConfig, size: Vector3) -> Vector3:
	return Vector3(size.x + config.giant_margin * 2.0, config.giant_stand_height, size.z + config.giant_margin * 2.0)


# Tries every way to share the stands out over the two walls and keeps the
# one that needs the shortest hall, going by the average curve.
func _fill_rows() -> void:
	var best: int = 0
	var shortest: float = INF
	for split: int in 1 << places.size():
		var needed: float = _lay(split)
		if needed < shortest - 0.01:
			shortest = needed
			best = split
	_lay(best)
	length = maxf(length, shortest - 4.0)  # settle() finds the rest


# Lays the stands out (bit i of `split` = place i stands at the pit side) and
# returns the length the hall needs.
func _lay(split: int) -> float:
	var used: Array[float] = [0.0, 0.0]
	var needed: float = 0.0
	for i: int in places.size():
		var size: Vector3 = places[i]["size"]
		var row: int = (split >> i) & 1
		var side: float = -1.0 if row == 1 else 1.0
		var x: float = side * (_half - _config.giant_from_wall - size.z * 0.5)
		var bend: float = 1.0 if _middle == INF else _middle / (_middle + x)  # shorter on the inside of the curve
		var before: float = _config.giant_aisle if used[row] > 0.0 else _config.giant_first
		places[i]["x"] = x
		places[i]["at"] = used[row] + (before + size.x * 0.5) * bend
		places[i]["turn"] = side * PI * 0.5 if places[i]["along"] else 0.0
		used[row] += (before + size.x) * bend
		needed = maxf(needed, used[row] - _into_round_end(_half - _config.giant_from_wall))
	return needed


# The centrepiece goes as deep into the round end as it looks good.
func _place_centre() -> void:
	centre_front = length
	if _centre.is_empty():
		return
	var size: Vector3 = _centre["size"]
	var deep: float = minf(_into_round_end(size.x * 0.5) - size.z * 0.5, _half * 0.5)
	_centre["at"] = length + deep
	centre_front = length + deep - size.z * 0.5


# Points round the edge of a stand, seen from above (museum space).
func _outline(bend: HallBend, start: float, place: Dictionary) -> PackedVector2Array:
	var x: float = place["x"]
	var at: Transform3D = bend.stand(Vector3(x, 0.0, -start - (place["at"] as float)), facing(x))
	var size: Vector3 = place["size"]
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in 9:
		var t: float = i / 8.0 - 0.5
		for s: float in [-0.5, 0.5]:
			for p: Vector3 in [at * Vector3(t * size.x, 0.0, s * size.z), at * Vector3(s * size.x, 0.0, t * size.z)]:
				out.append(Vector2(p.x, p.z))
	return out


# Least distance (m) between two outlines.
static func _gap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var near: float = INF
	for p: Vector2 in a:
		for q: Vector2 in b:
			near = minf(near, p.distance_squared_to(q))
	return sqrt(near)


# How far past the arch an outline begins (m).
static func _past_arch(bend: HallBend, start: float, outline: PackedVector2Array) -> float:
	var arch: Transform3D = bend.frame(-start).affine_inverse()
	var near: float = INF
	for p: Vector2 in outline:
		near = minf(near, -(arch * Vector3(p.x, 0.0, p.y)).z)
	return near


# How far into the round end something reaching `x` from the middle can go.
func _into_round_end(x: float) -> float:
	var radius: float = _half - _config.giant_aisle
	return sqrt(maxf(radius * radius - x * x, 0.0))
