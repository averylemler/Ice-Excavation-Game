class_name MuseumSite
extends RefCounted
## Where the museum stands and how it curves: the front door is at the end of
## the boardwalk, facing the camp, and the halls follow the pit's edge to both
## sides (Avery: "organically shaped around the pit, so it curves around the
## edge"). The curve is the rim's own wobbly outline, softened, so every size
## of pit gives the building its own shape.
## Museum space: the door is the origin, +z looks at the camp.
## Pure math from PitConfig. Must NOT create nodes.

## Degrees between points of the curve while it is worked out.
const TURN: float = 0.5
## Metres of curve beyond the ends of the halls.
const SPARE: float = 4.0

## From the camp centre (world origin) to the door: direction and metres.
var direction: Vector2 = Vector2.RIGHT
var front: float = 0.0
## Length of the boardwalk from the camp deck to the door (m).
var bridge_length: float = 0.0
## Least radius (m) the pit-side wall is planned to curve with.
var tightest: float = INF

var _config: MuseumConfig = null
var _pit: PitConfig = null
var _centre: Vector2 = Vector2.ZERO  # the pit's, seen from the camp


## Finds the door for the pit as it is now.
func _init(config: MuseumConfig, pit: PitConfig) -> void:
	_config = config
	_pit = pit
	_centre = PitOutline.centre(pit) - pit.camp_center
	direction = Vector2.from_angle(deg_to_rad(pit.walkway_degrees))
	var side: Vector2 = direction.orthogonal() * config.entrance_width * 0.5
	while front < 300.0 and not _is_clear([direction * front, direction * front + side, direction * front - side]):
		front += 0.25
	front += config.gap_past_rim
	bridge_length = front - _deck_edge()
	tightest = (direction * (front + config.entrance_length) - _centre).length() * config.tightest_bend


## The curve for halls of this layout, in museum space. Also settles the
## layout's giants along it, which can make their hall longer.
func bend(layout: MuseumLayout) -> HallBend:
	var half: float = layout.hall_width * 0.5 + _config.wall_thickness
	var before: float = layout.main_length * 0.5 + SPARE
	var after: float = layout.main_length * 0.5 + layout.giant_length + SPARE
	# The giant finds hall is wider, so it reaches closer to the pit.
	var closer: float = (layout.giant_width - layout.hall_width) * 0.5
	var lift: float = 0.0
	var line: PackedVector2Array = PackedVector2Array()
	var zero: int = 0
	while lift < 200.0:
		var back: PackedVector2Array = _march(half, before, 1.0, lift)
		var on: PackedVector2Array = _march(half, after, -1.0, lift)
		zero = back.size() - 1
		back.reverse()
		line = back + on.slice(1)
		var clear: bool = true
		for i: int in line.size():
			var way: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			var wall: Vector2 = line[i] - Vector2(-way.y, way.x) * (half + (closer if i > zero else 0.0))
			clear = clear and _rim_gap(wall) >= _config.wall_past_rim
		if clear:
			break
		lift += 1.0
	for i: int in line.size():
		line[i] = _to_museum(line[i])
	var out: HallBend = HallBend.new(line, zero, layout.main_length * 0.5)
	out.end_at(layout.total_length())
	return out if layout.settle(out) else bend(layout)


## Metres from the pit's rim to a point of museum space (tests; below 0 = over the pit).
func rim_gap_at(p: Vector3) -> float:
	return _rim_gap(from_camp(p))


## A point of museum space seen from above, from the camp centre (world x, z).
func from_camp(p: Vector3) -> Vector2:
	var ahead: Vector2 = -direction  # museum +z, seen from above
	return direction * front + ahead * p.z + Vector2(ahead.y, -ahead.x) * p.x


# The middle line of the halls from the front door outward: `sign` = which way
# round the pit. `lift` moves the wings away from the pit, not the door.
func _march(half: float, long: float, sign: float, lift: float) -> PackedVector2Array:
	var door: Vector2 = direction * (front + _config.entrance_length) - _centre
	var middle: float = door.angle()
	var out: PackedVector2Array = PackedVector2Array()
	var gone: float = 0.0
	var angle: float = middle
	while gone < long and out.size() < 1000:
		var p: Vector2 = _wall_point(angle, door, middle, lift)
		var way: Vector2 = _wall_point(angle - 0.01, door, middle, lift) - _wall_point(angle + 0.01, door, middle, lift)
		p += Vector2(-way.y, way.x).normalized() * half
		if not out.is_empty():
			gone += p.distance_to(out[-1])
		out.append(p)
		angle += sign * deg_to_rad(TURN)
	return out


# The pit-side wall in direction `angle` from the pit's centre: through the
# back of the entrance, square to the boardwalk there.
func _wall_point(angle: float, door: Vector2, middle: float, lift: float) -> Vector2:
	var out: Vector2 = door.normalized()
	var square: float = -door.length() * out.orthogonal().dot(direction) / out.dot(direction)  # slope at the door
	var slope: float = (_soft_rim(middle + 0.01) - _soft_rim(middle - 0.01)) / 0.02
	var r: float = door.length() + _soft_rim(angle) - _soft_rim(middle) + (square - slope) * sin(angle - middle) \
			+ lift * (1.0 - cos(angle - middle))
	return _centre + Vector2.from_angle(angle) * r


# The rim's radius with its smallest wobbles smoothed out.
func _soft_rim(angle: float) -> float:
	var sum: float = 0.0
	for i: int in range(-3, 4):
		sum += PitOutline.radius_at(_pit, angle + deg_to_rad(_config.soften_degrees) * i / 3.0)
	return sum / 7.0


func _to_museum(world: Vector2) -> Vector2:
	var p: Vector2 = world - direction * front
	var ahead: Vector2 = -direction
	return Vector2(p.dot(Vector2(ahead.y, -ahead.x)), p.dot(ahead))


func _rim_gap(world: Vector2) -> float:
	var p: Vector2 = world - _centre
	return p.length() - PitOutline.radius_at(_pit, p.angle())


func _is_clear(points: PackedVector2Array) -> bool:
	for p: Vector2 in points:
		if _rim_gap(p) <= 0.0:
			return false
	return true


# Distance from the camp centre to the deck's edge toward the door.
func _deck_edge() -> float:
	var half: Vector2 = _pit.camp_size * 0.5
	var tx: float = half.x / absf(direction.x) if absf(direction.x) > 0.001 else INF
	var tz: float = half.y / absf(direction.y) if absf(direction.y) > 0.001 else INF
	return minf(tx, tz)
