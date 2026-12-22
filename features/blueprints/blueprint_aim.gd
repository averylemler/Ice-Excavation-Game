class_name BlueprintAim
extends RefCounted
## Where the local player is pointing while placing a blueprint, and the
## helpers a BlueprintKind's `fit` needs to turn that into a spot: the floor
## under the crosshair, or where the look ray passes a height. World space.
## Must NOT change game state.

## Steps this far (m) out of the surface you look at before looking for the
## floor, so a point on a wall finds the floor at its foot.
const BACK_OFF: float = 0.2
const DOWN_REACH: float = 120.0
## A surface leaning less than this (normal's y) counts as floor.
const FLOOR_NORMAL: float = 0.7
## A ray can slip through the seam between two ice triangles, so the floor is
## looked for twice, this far apart (m).
const SEAM: float = 0.03

## The player's eyes and the way they look.
var from: Vector3 = Vector3.ZERO
var dir: Vector3 = Vector3.FORWARD
## What they look at (the hit point).
var pos: Vector3 = Vector3.ZERO
var normal: Vector3 = Vector3.UP
## Where the player stands.
var feet: Vector3 = Vector3.ZERO
## The way the player faces (their yaw) plus the wheel's turn.
var yaw: float = 0.0
var space: PhysicsDirectSpaceState3D = null
var exclude: Array[RID] = []


## The floor under the crosshair: `pos` itself on the ground, the foot of the
## wall when looking at a wall, the floor below when looking at a roof.
func floor_point() -> Vector3:
	if normal.y > FLOOR_NORMAL:
		return pos
	var start: Vector3 = pos + normal * BACK_OFF
	return Vector3(start.x, floor_y(start), start.z)


## World height of the ice or ground below `at`.
func floor_y(at: Vector3) -> float:
	return maxf(_ray_down(at), _ray_down(at + Vector3(SEAM, 0.0, SEAM * 0.6)))


func _ray_down(at: Vector3) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at, at + Vector3.DOWN * DOWN_REACH, PhysicsLayers.ICE_WALK | PhysicsLayers.WORLD)
	query.exclude = exclude
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return at.y - DOWN_REACH
	return (hit["position"] as Vector3).y


## Where the look ray passes world height `y` on its way to `pos` (looking
## into a hole: the point over it, level with its rim), or `pos` if it doesn't.
func at_height(y: float) -> Vector3:
	if from.y <= y or pos.y >= y:
		return pos
	return from.lerp(pos, (from.y - y) / (from.y - pos.y))


## The way the player looks, flat on the ground and turned by the wheel.
func forward() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD


## A placement at `a`, reaching to `b`, facing `facing` (see BlueprintKind.fit).
static func spot(a: Vector3, b: Vector3, facing: float) -> Dictionary:
	return {"a": a, "b": b, "yaw": facing}
