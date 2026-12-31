class_name HallBend
extends RefCounted
## Bends the straight halls the museum is planned in (hall space: they run
## back along -z, x across) along a curve seen from above, so the building
## follows the pit's edge. x = 0 lies on the curve; +x is the curve's right
## side (away from the pit).
## Pure math. Must NOT create nodes or know about the pit (MuseumSite does).

## Distance (m) between two stored points of the curve.
const STEP: float = 0.25

var _points: PackedVector2Array = PackedVector2Array()  # x, z
var _rights: PackedVector2Array = PackedVector2Array()  # unit vectors toward +x
var _from: float = 0.0  # how far along the first point is
var _end: float = INF  # straight on from here


## `line`: points (x, z) along the way the halls run, close together.
## The point at line[zero] is hall-space z = 0 + `zero_at` metres along.
func _init(line: PackedVector2Array, zero: int, zero_at: float) -> void:
	var along: PackedFloat32Array = PackedFloat32Array([0.0])
	for i: int in range(1, line.size()):
		along.append(along[i - 1] + line[i].distance_to(line[i - 1]))
	_from = zero_at - along[zero]
	var i: int = 0
	var count: int = floori(along[-1] / STEP)
	for k: int in count + 1:
		var d: float = k * STEP
		while i < line.size() - 2 and along[i + 1] < d:
			i += 1
		_points.append(line[i].lerp(line[i + 1], (d - along[i]) / maxf(along[i + 1] - along[i], 0.0001)))
	for k: int in _points.size():
		var way: Vector2 = (_points[mini(k + 1, count)] - _points[maxi(k - 1, 0)]).normalized()
		_rights.append(Vector2(-way.y, way.x))


## A half circle of `radius` round the end of a hall: starts on the right of
## `end` (its x), goes round the front (its -z) to the left. The arc's right
## side is the outside.
static func round_end(end: Transform3D, radius: float) -> HallBend:
	var line: PackedVector2Array = PackedVector2Array()
	for i: int in range(-4, 65):
		var a: float = PI * i / 60.0
		var p: Vector3 = end * Vector3(cos(a) * radius, 0.0, -sin(a) * radius)
		line.append(Vector2(p.x, p.z))
	return HallBend.new(line, 4, 0.0)


## The halls end `along` metres down hall space: from there on (inside the
## round end) the curve goes straight ahead, as the round end does.
func end_at(along: float) -> void:
	_end = along


## The place and turn of the hall's middle line at hall-space `z`.
func frame(z: float) -> Transform3D:
	if -z > _end:
		return frame(-_end).translated_local(Vector3(0.0, 0.0, z + _end))
	var t: float = clampf((-z - _from) / STEP, 0.0, _points.size() - 1.001)
	var i: int = int(t)
	var p: Vector2 = _points[i].lerp(_points[i + 1], t - i)
	var r: Vector2 = _rights[i].lerp(_rights[i + 1], t - i).normalized()
	return Transform3D(Basis(Vector3(r.x, 0.0, r.y), Vector3.UP, Vector3(-r.y, 0.0, r.x)), Vector3(p.x, 0.0, p.y))


## Where a point of the straight plan ends up.
func bent(p: Vector3) -> Vector3:
	return frame(p.z) * Vector3(p.x, p.y, 0.0)


## The place and turn of something standing at `p`, turned `facing` (rotation.y).
func stand(p: Vector3, facing: float = 0.0) -> Transform3D:
	return frame(p.z) * Transform3D(Basis(Vector3.UP, facing), Vector3(p.x, p.y, 0.0))


## The z (after bending) of the line `hall_x` beside the curve where it passes
## x = `at`; searched within `near` metres of hall-space `z`.
func z_where(at: float, hall_x: float, z: float, near: float = 14.0) -> float:
	var best: float = INF
	var out: float = 0.0
	var d: float = -near
	while d <= near:
		var p: Vector3 = bent(Vector3(hall_x, 0.0, z + d))
		if absf(p.x - at) < best:
			best = absf(p.x - at)
			out = p.z
		d += 0.1
	return out
