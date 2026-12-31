class_name VillageParts
extends RefCounted
## Everything one building of Bearville is made of, sorted by what it is made
## of: ice blocks, timber, snow, windows, icicles, lamps and chimneys. The
## shape scripts (VillageHomes, VillageLandmarks, VillageTall) fill it in and
## VillageBuilding draws it. Each part is a Transform3D of a 1 m cube
## (stretched to its size) in the building's own space: y up, door toward +z.
## Pure math, no nodes. The same call always gives the same building.

## How far (radians) and how much (m) hand-cut blocks are off from straight.
const TILT: float = 0.012
const SHIFT: float = 0.008

var blocks: Array[Transform3D] = []
var timber: Array[Transform3D] = []
var snow: Array[Transform3D] = []
var panes: Array[Transform3D] = []
var icicles: Array[Transform3D] = []
## Where lanterns hang, and where smoke comes out of chimneys.
var lamps: Array[Vector3] = []
var chimneys: Array[Vector3] = []

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 77


## Lays one ice block of `size` centred at `at`, turned by `basis`, a hair off
## straight as if cut by hand.
func block(size: Vector3, at: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var off: Basis = Basis.from_euler(Vector3(_off(TILT), _off(TILT), _off(TILT)) * minf(1.0, 0.5 / size.length()))
	blocks.append(Transform3D((basis * off).scaled_local(size), at + basis * Vector3(0.0, 0.0, _off(SHIFT))))


## Adds a board or beam.
func wood(size: Vector3, at: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	timber.append(Transform3D(basis.scaled_local(size), at))


## Adds a beam from `a` to `b`, `wide` and `thick` across.
func beam(a: Vector3, b: Vector3, wide: float, thick: float) -> void:
	var along: Vector3 = b - a
	var other: Vector3 = Vector3.UP if absf(along.normalized().y) < 0.95 else Vector3.BACK
	var x: Vector3 = other.cross(along).normalized()
	var z: Vector3 = along.normalized()
	timber.append(Transform3D(Basis(x * wide, z.cross(x) * thick, along), (a + b) * 0.5))


## Adds a pillow of snow.
func snow_on(size: Vector3, at: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	snow.append(Transform3D(basis.scaled_local(size), at))


## Drifts of snow against the foot of a building: half size `half` (x, z),
## round or square, left out toward the door (+z).
func drifts(half: Vector2, is_round: bool, count: int = 11) -> void:
	for i: int in count:
		var angle: float = TAU * (i + 0.5) / count + _off(0.12)
		if absf(wrapf(angle, -PI, PI)) < 0.42:
			continue
		var dir: Vector2 = Vector2(sin(angle), cos(angle))
		if not is_round:
			dir /= maxf(absf(dir.x), absf(dir.y))
		var at: Vector3 = Vector3(dir.x * half.x, 0.02, dir.y * half.y)
		var turn: float = angle if is_round else roundf(angle / (PI * 0.5)) * PI * 0.5
		var long: float = TAU * maxf(half.x, half.y) / count * _rng.randf_range(1.25, 1.7)
		snow_on(Vector3(long, _rng.randf_range(0.3, 0.62), _rng.randf_range(0.55, 0.8)), at, Basis(Vector3.UP, turn + _off(0.15)))


## A window of `wide` x `high` with its middle at `at` on a wall that faces
## `basis`.z: the pane, a timber frame, a sill, and snow on it.
func window(at: Vector3, wide: float, high: float, basis: Basis = Basis.IDENTITY, snowy: bool = true) -> void:
	panes.append(Transform3D(basis.scaled_local(Vector3(wide, high, 0.04)), at))
	for side: float in [-1.0, 1.0]:
		wood(Vector3(0.07, high + 0.1, 0.12), at + basis * Vector3(side * (wide * 0.5 + 0.03), 0.0, 0.02), basis)
	wood(Vector3(wide + 0.24, 0.08, 0.14), at + basis * Vector3(0.0, high * 0.5 + 0.05, 0.03), basis)
	wood(Vector3(wide + 0.26, 0.06, 0.22), at + basis * Vector3(0.0, -high * 0.5 - 0.04, 0.06), basis)
	if snowy:
		snow_on(Vector3(wide + 0.2, 0.09, 0.19), at + basis * Vector3(0.0, -high * 0.5 + 0.02, 0.08), basis)


## A plank door of `wide` x `high` standing on `foot` in a wall that faces
## `basis`.z, with a frame, battens, a handle and a doorstep.
func door(foot: Vector3, wide: float, high: float, basis: Basis = Basis.IDENTITY) -> void:
	var planks: int = maxi(3, roundi(wide / 0.17))
	for i: int in planks:
		var x: float = wide * ((i + 0.5) / planks - 0.5)
		wood(Vector3(wide / planks - 0.008, high, 0.06), foot + basis * Vector3(x, high * 0.5, 0.0), basis)
	wood(Vector3(wide, high, 0.03), foot + basis * Vector3(0.0, high * 0.5, -0.03), basis)
	for y: float in [0.22, 0.78]:
		wood(Vector3(wide * 0.94, 0.11, 0.035), foot + basis * Vector3(0.0, high * y, 0.045), basis)
	for side: float in [-1.0, 1.0]:
		wood(Vector3(0.12, high + 0.06, 0.2), foot + basis * Vector3(side * (wide * 0.5 + 0.06), high * 0.5, 0.02), basis)
	wood(Vector3(wide + 0.4, 0.14, 0.24), foot + basis * Vector3(0.0, high + 0.07, 0.03), basis)
	wood(Vector3(0.035, 0.16, 0.05), foot + basis * Vector3(wide * 0.36, high * 0.5, 0.07), basis)
	block(Vector3(wide + 0.36, 0.1, 0.45), foot + basis * Vector3(0.0, 0.05, 0.3), basis)


## Icicles hanging along the line from `a` to `b`, about `each` m apart, up to `longest`.
func hang_icicles(a: Vector3, b: Vector3, each: float, longest: float) -> void:
	var count: int = roundi(a.distance_to(b) / each)
	for i: int in count:
		if _rng.randf() < 0.22:
			continue
		var long: float = longest * pow(_rng.randf(), 1.8) + 0.05
		var wide: float = 0.022 + long * 0.075
		var at: Vector3 = a.lerp(b, (i + _rng.randf()) / count) + Vector3.DOWN * long * 0.5
		icicles.append(Transform3D(Basis.from_scale(Vector3(wide, long, wide)), at))


## A pitched roof with its ridge along x over walls of half size `half`: its
## boards, rafters, a thick blanket of snow, and icicles along both eaves.
## `rise` is how far the ridge is above the wall tops at `base`.
func pitched_roof(base: Vector3, half: Vector2, rise: float, over: Vector2 = Vector2(0.28, 0.3)) -> void:
	var slope: float = atan2(rise, half.y)
	var run: float = Vector2(rise, half.y).length()
	var length: float = run + over.y
	for side: float in [-1.0, 1.0]:
		var turn: Basis = Basis(Vector3.RIGHT, side * slope)
		var ridge: Vector3 = base + Vector3.UP * (rise + 0.06)
		var down: Vector3 = turn * Vector3(0.0, 0.0, side)
		var out: Vector3 = turn * Vector3.UP
		wood(Vector3((half.x + over.x) * 2.0 - 0.04, 0.04, length), ridge + down * length * 0.5 - out * 0.02, turn)
		var boards: int = maxi(3, roundi(length / 0.3))
		for i: int in boards:  # boards lap over each other like shingles
			var at: Vector3 = ridge + down * length * (i + 0.5) / boards + out * 0.03
			wood(Vector3((half.x + over.x) * 2.0, 0.045, length / boards * 1.2), at, turn * Basis(Vector3.RIGHT, side * 0.07))
		for x: float in [-1.0, 1.0]:  # barge boards at the gable ends
			var end: Vector3 = Vector3(x * (half.x + over.x), -0.03, 0.0)
			beam(ridge + end + out * 0.02, ridge + end + down * (length + 0.03) + out * 0.02, 0.06, 0.2)
		snow_on(Vector3((half.x + over.x) * 2.0 + 0.05, 0.24, length + 0.02), ridge + down * (length * 0.5 + 0.02) + out * 0.15, turn)
		var eave: Vector3 = ridge + down * length + out * 0.02
		hang_icicles(eave + Vector3.LEFT * half.x, eave + Vector3.RIGHT * half.x, 0.13, 0.42)
	snow_on(Vector3((half.x + over.x) * 2.0 + 0.02, 0.26, 0.42), base + Vector3.UP * (rise + 0.2))
	for x: float in [-1.0, 1.0]:  # upright boards close the gables
		var boards: int = maxi(4, roundi(half.y * 2.0 / 0.2))
		for i: int in boards:
			var z: float = half.y * 2.0 * ((i + 0.5) / boards - 0.5)
			var high: float = rise * (1.0 - absf(z) / half.y) + 0.04
			wood(Vector3(0.09, high, half.y * 2.0 / boards - 0.008), base + Vector3(x * (half.x - 0.03), high * 0.5, z))


## A chimney of ice blocks from `foot`, `high` m tall, with a snow cap and smoke.
func chimney(foot: Vector3, high: float, wide: float = 0.36) -> void:
	var courses: int = maxi(2, roundi(high / 0.22))
	for i: int in courses:
		var more: float = 0.07 if i == courses - 1 else 0.0
		block(Vector3(wide + more, high / courses, wide + more), foot + Vector3.UP * high * (i + 0.5) / courses,
				Basis(Vector3.UP, _off(0.05)))
	snow_on(Vector3(wide + 0.1, 0.1, wide + 0.1), foot + Vector3.UP * (high + 0.02))
	chimneys.append(foot + Vector3.UP * (high + 0.08))


## Puts every list in building order, bottom to top.
func sort_up() -> void:
	for list: Array[Transform3D] in [blocks, timber, snow, panes, icicles]:
		list.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.y < b.origin.y)


func _off(by: float) -> float:
	return _rng.randf_range(-by, by)
