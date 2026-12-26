extends RefCounted
## The shape of the trader's arm, for build_trader_rig.gd: a round tube of fur
## from the shoulder over the elbow into the forearm. The skin cut from the
## model lies over it, so a raised arm is closed all the way round. Dev tool.

## Rings along the tube, and sides of each.
const RINGS: int = 26
const SIDES: int = 20
## The middle of the arm at x above 0 (m): shoulder, elbow, and inside the
## forearm just before the paw, where the tube stops.
const MIDDLE: Array[Vector3] = [Vector3(0.39, 1.2, 0.04), Vector3(0.475, 0.94, 0.09), Vector3(0.365, 0.895, 0.355)]
## How thick it is there (radius, m).
const RADII: PackedFloat32Array = [0.125, 0.155, 0.1]
## Skin may stick out this far (m) on the upper arm, and on the forearm, which
## keeps its own shape. Skin further out than that is side of the body: it is
## folded this far under the fur, over FOLD m.
const OVER: float = 0.012
const OVER_FOREARM: float = 0.015
const UNDER: float = 0.006
const FOLD: float = 0.035
## So is the edge of the cut, over this much skin.
const EDGE: float = 0.07

var _shoulder: Vector3
var _elbow: Vector3
var _hand: Vector3


## `side`: 0 for the arm at x below 0, 1 above.
func _init(side: int) -> void:
	_shoulder = BearSkin.joint(MIDDLE[0], side)
	_elbow = BearSkin.joint(MIDDLE[1], side)
	_hand = BearSkin.joint(MIDDLE[2], side)


## Where skin of the arm at `p` goes: [point, normal]. `deep`: how far it is
## from the cut (m). The forearm keeps its shape, apart from the cut edge.
func fit(p: Vector3, normal: Vector3, deep: float) -> Array[Vector3]:
	var on: Vector2 = _closest(p)
	var middle: Vector3 = _straight(on.x)
	var off: Vector3 = p - middle
	var limit: float = _radius(on.x)
	var forearm: float = smoothstep(1.2, 1.6, on.x)
	var over: float = lerpf(OVER, OVER_FOREARM, forearm)
	var out: float = clampf(on.y, limit + 0.006, limit + over)  # never under the tube's fur
	var fold: float = maxf(smoothstep(0.01, 0.01 + FOLD, on.y - limit - over), smoothstep(EDGE, 0.0, deep))
	out = lerpf(out, limit - UNDER, fold)
	# The top of the shoulder stays as it is, and so does the paw.
	var kept: float = maxf(smoothstep(1.24, 1.36, p.y), smoothstep(1.55, 2.0, on.x) * smoothstep(0.0, EDGE, deep))
	out = lerpf(out, on.y, kept)
	if is_equal_approx(out, on.y):
		return [p, normal]
	var turned: float = 1.0 - kept  # lit like the tube
	return [middle + off * (out / on.y), normal.lerp(off.normalized(), turned).normalized()]


## Whether the tube can show here instead of the model's skin: not on the paw
## and the top of the shoulder.
func covers(p: Vector3) -> bool:
	return p.y < 1.3 and _closest(p).x < 1.75


## Whether `p` is on the side of the arm that lay against the body.
func is_inner(p: Vector3) -> bool:
	var off: Vector3 = p - _straight(_closest(p).x)
	return off.x * signf(_elbow.x) < 0.1 * off.length()


## The tube's triangles, as corners of [point, normal, picture spot (0..1)].
func tube() -> Array[Array]:
	var rings: Array[Array] = []
	var turn: Vector3 = Vector3.RIGHT
	for r: int in RINGS + 1:
		var t: float = 2.0 * r / RINGS
		var along: Vector3 = (_bent(t + 0.02) - _bent(t - 0.02)).normalized()
		turn = (turn - along * turn.dot(along)).normalized()
		var ring: Array[Array] = []
		for s: int in SIDES + 1:
			var normal: Vector3 = turn.rotated(along, TAU * s / SIDES)
			var spot: Vector2 = Vector2(absf(1.0 - 2.0 * s / SIDES), float(r) / RINGS)
			ring.append([_bent(t) + normal * _radius(t), normal, spot])
		rings.append(ring)
	var out: Array[Array] = []
	for r: int in RINGS:
		for s: int in SIDES:
			for spot: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				out.append(rings[r + spot.x][s + spot.y])
	return out


# How thick the arm is at `t` (0 shoulder, 1 elbow, 2 paw).
func _radius(t: float) -> float:
	return lerpf(RADII[0], RADII[1], smoothstep(0.0, 1.0, t)) if t < 1.0 else lerpf(RADII[1], RADII[2], smoothstep(1.4, 2.0, t))


# The middle of the arm at `t`, with a corner at the elbow.
func _straight(t: float) -> Vector3:
	return _shoulder.lerp(_elbow, t) if t < 1.0 else _elbow.lerp(_hand, t - 1.0)


# The same with the elbow rounded off.
func _bent(t: float) -> Vector3:
	const ROUND: float = 0.35
	if absf(t - 1.0) >= ROUND:
		return _straight(t)
	var k: float = (t - 1.0 + ROUND) / (2.0 * ROUND)
	var a: Vector3 = _straight(1.0 - ROUND)
	var b: Vector3 = _straight(1.0 + ROUND)
	return a.lerp(_elbow, k).lerp(_elbow.lerp(b, k), k)


# The place on the arm's middle closest to `p`: (t, distance).
func _closest(p: Vector3) -> Vector2:
	var best: Vector2 = Vector2(0.0, INF)
	for i: int in 2:
		var a: Vector3 = _shoulder if i == 0 else _elbow
		var way: Vector3 = (_elbow if i == 0 else _hand) - a
		var t: float = clampf((p - a).dot(way) / way.length_squared(), 0.0, 1.0)
		var far: float = p.distance_to(a + way * t)
		if far < best.y:
			best = Vector2(i + t, far)
	return best
