class_name SawSlot
extends RefCounted
## One straight piece of a saw cut: a thin groove `half_kerf * 2` wide that
## follows the drawn line from a to b and goes straight into the ice along
## `into`, from depth `top` to depth `bottom` (depth = position.dot(into)).
## distance() is a true signed distance (negative inside the groove), so the
## pit can skip far blocks of points. Works in any space (pit or block).
## Pure math. Must NOT change ice or know about tools.

var a: Vector3 = Vector3.ZERO
var b: Vector3 = Vector3.ZERO
## Unit direction the blade goes into the ice.
var into: Vector3 = Vector3.DOWN
var top: float = 0.0
var bottom: float = 0.0
var half_kerf: float = 0.045

# a and b moved onto the plane through the origin across `into`.
var _a_flat: Vector3 = Vector3.ZERO
var _ab_flat: Vector3 = Vector3.ZERO
var _ab_len2: float = 0.0


## A groove along a..b, from depth p_top to p_bottom along p_into.
static func create(p_a: Vector3, p_b: Vector3, p_into: Vector3, p_top: float, p_bottom: float,
		p_half_kerf: float) -> SawSlot:
	var slot: SawSlot = SawSlot.new()
	slot.a = p_a
	slot.b = p_b
	slot.into = p_into.normalized()
	slot.top = minf(p_top, p_bottom)
	slot.bottom = maxf(p_top, p_bottom)
	slot.half_kerf = p_half_kerf
	slot._a_flat = p_a - slot.into * p_a.dot(slot.into)
	slot._ab_flat = (p_b - slot.into * p_b.dot(slot.into)) - slot._a_flat
	slot._ab_len2 = slot._ab_flat.length_squared()
	return slot


## Signed distance from p to the groove (negative = inside).
func distance(p: Vector3) -> float:
	var s: float = p.dot(into)
	var flat: Vector3 = p - into * s
	var t: float = 0.0 if _ab_len2 <= 0.0 else clampf((flat - _a_flat).dot(_ab_flat) / _ab_len2, 0.0, 1.0)
	var side: float = flat.distance_to(_a_flat + _ab_flat * t) - half_kerf
	var deep: float = absf(s - (top + bottom) * 0.5) - (bottom - top) * 0.5
	return Vector2(maxf(side, 0.0), maxf(deep, 0.0)).length() + minf(maxf(side, deep), 0.0)


## Box holding the whole groove.
func bounds() -> AABB:
	var box: AABB = AABB(_a_flat + into * top, Vector3.ZERO)
	for p: Vector3 in [_a_flat + into * bottom, _a_flat + _ab_flat + into * top, _a_flat + _ab_flat + into * bottom]:
		box = box.expand(p)
	return box.grow(half_kerf)


## Length of the groove along the line.
func length() -> float:
	return sqrt(_ab_len2)
