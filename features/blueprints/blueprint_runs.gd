class_name BlueprintRuns
extends RefCounted
## Pure helpers for run blueprints (belts): which joined blueprints one
## pour of ice runs on into, and flat lengths. No state; same on every PC.

## Run blueprints whose ends are this close (m) count as one run when filling.
const JOIN_DISTANCE: float = 0.6


## Indexes in `list` to pour into, starting with `start`: just `start` for a
## machine; for a run (`is_run`), then each blueprint of the same kind joined
## end to end, one step along the run at a time. Empty if `start` < 0.
static func fill_order(list: Array[Dictionary], start: int, is_run: bool) -> Array[int]:
	var order: Array[int] = []
	if start < 0:
		return order
	order.append(start)
	var k: int = 0
	while is_run and k < order.size():
		var bp: Dictionary = list[order[k]]
		for i: int in list.size():
			if not order.has(i) and list[i]["kind"] == bp["kind"] and _joined(bp, list[i]):
				order.append(i)
		k += 1
	return order


## Distance from p to q on the ground (y ignored).
static func flat(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()


static func _joined(one: Dictionary, other: Dictionary) -> bool:
	for p: Vector3 in [one["a"] as Vector3, one["b"] as Vector3]:
		for q: Vector3 in [other["a"] as Vector3, other["b"] as Vector3]:
			if flat(p, q) <= JOIN_DISTANCE:
				return true
	return false
