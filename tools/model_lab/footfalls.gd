extends RefCounted
## Works out from a filmed walk when each paw is on the ground and how far it
## slides while it is. Pure math, tested in tests/model_lab/. A planted paw
## should stay where it landed while the body moves over it; a paw that moves
## along the ground slides ("moonwalks").
## Dev tool. Must NOT create nodes.

## A paw this close to the ground (m) counts as standing on it.
const GROUND: float = 0.01
## Slide per step (m) up to which a walk is good, and up to which it is so-so.
const GOOD: float = 0.01
const FAIR: float = 0.05
## Shortest walk cycle looked for (s).
const MIN_CYCLE: float = 0.25


## Studies `film`: one Dictionary per moment with "points", an Array (one per
## paw) of PackedVector3Array (the same sole points each time, world space),
## `dt` seconds apart, for a body walking along +z at `speed` m/s.
## Returns stride (m), cycle (s), slide (m, the worst step), travel (m the body moves
## during that step: as much slide as travel means the bear skates), sinks (m, deepest
## under the ground), leg_speed (m/s, how fast planted paws swing back, the
## speed this walk fits), verdict ("pass", "warn", "fail"), down (share of the
## time with 0, 1, 2... paws down) and paws: Array of {lands, ground, slide,
## bars}. Shares are of one stride; bars run over two strides (0 to 2).
func study(film: Array[Dictionary], dt: float, speed: float) -> Dictionary:
	var paws: int = (film[0]["points"] as Array).size()
	var cycle: int = _cycle(film, dt, speed)
	var out: Dictionary = {"speed": speed, "cycle": cycle * dt, "stride": cycle * dt * speed, "slide": 0.0, "travel": 0.0, "sinks": 0.0,
			"leg_speed": 0.0, "paws": []}
	var contact: Array[PackedByteArray] = []
	var back: PackedFloat64Array = PackedFloat64Array()
	for p: int in paws:
		var down: PackedByteArray = PackedByteArray()
		var moved: PackedFloat64Array = PackedFloat64Array()
		for i: int in film.size() - 1:
			var now: PackedVector3Array = (film[i]["points"] as Array)[p]
			var next: PackedVector3Array = (film[i + 1]["points"] as Array)[p]
			var low: int = _lowest(now)
			down.append(1 if now[low].y <= GROUND else 0)
			out["sinks"] = maxf(out["sinks"] as float, -now[low].y)
			var step: Vector3 = next[low] - now[low]
			moved.append(Vector2(step.x, step.z).length())
			if down[i] == 1 and step.z / dt < speed:  # swinging back under the body
				back.append(speed - step.z / dt)
		contact.append(down)
		(out["paws"] as Array).append({"moved": moved})
	var start: int = maxi(_landing(contact[0], 0), 0)
	for p: int in paws:
		var paw: Dictionary = (out["paws"] as Array)[p]
		var worst_step: Vector2 = _worst_slide(contact[p], paw["moved"] as PackedFloat64Array, start, cycle)
		paw.erase("moved")
		paw["slide"] = worst_step.x
		if worst_step.x > (out["slide"] as float):
			out["slide"] = worst_step.x
			out["travel"] = worst_step.y * dt * speed
		var lands: int = _landing(contact[p], start)
		paw["lands"] = -1.0 if lands < 0 else fmod(float(lands - start) / cycle, 1.0)
		paw["ground"] = _share(contact[p], start, cycle)
		paw["bars"] = _bars(contact[p], start, cycle)
	for b: float in back:
		out["leg_speed"] = (out["leg_speed"] as float) + b / back.size()
	out["down"] = _down(contact, start, cycle)
	var worst: float = out["slide"]
	out["verdict"] = "pass" if worst <= GOOD else "warn" if worst <= FAIR else "fail"
	if (out["paws"] as Array).any(func(p: Dictionary) -> bool: return (p["ground"] as float) == 0.0):
		out["verdict"] = "fail"  # a paw that never touches the ground can't slide, but isn't walking either
	return out


# Frames in one walk cycle: when every paw is back where it was, seen from the body.
func _cycle(film: Array[Dictionary], dt: float, speed: float) -> int:
	var first: int = ceili(MIN_CYCLE / dt)
	var best: int = first
	var least: float = INF
	var errors: PackedFloat64Array = PackedFloat64Array()
	for shift: int in range(first, film.size() / 3):
		var error: float = 0.0
		for i: int in range(0, film.size() / 3, 7):
			for p: int in (film[0]["points"] as Array).size():
				var a: Vector3 = ((film[i]["points"] as Array)[p] as PackedVector3Array)[0]
				var b: Vector3 = ((film[i + shift]["points"] as Array)[p] as PackedVector3Array)[0]
				error += (b - a - Vector3(0.0, 0.0, speed * dt * shift)).length_squared()
		errors.append(error)
		least = minf(least, error)
	var most: float = 0.0
	for e: float in errors:
		most = maxf(most, e)
	for i: int in errors.size():  # the first repeat, not a later one that fits a hair better
		if errors[i] <= least + most * 0.002:
			best = first + i
			while i + 1 < errors.size() and errors[i + 1] < errors[i]:
				i += 1
				best = first + i
			break
	return best


func _lowest(points: PackedVector3Array) -> int:
	var low: int = 0
	for i: int in points.size():
		if points[i].y < points[low].y:
			low = i
	return low


# The first frame from `from` on where the paw touches down, or -1.
func _landing(down: PackedByteArray, from: int) -> int:
	for i: int in range(maxi(from, 1), down.size()):
		if down[i] == 1 and down[i - 1] == 0:
			return i
	return -1


# The furthest a paw slides in one step (or in one cycle, if it never lifts),
# and how many frames that step takes.
func _worst_slide(down: PackedByteArray, moved: PackedFloat64Array, start: int, cycle: int) -> Vector2:
	var worst: Vector2 = Vector2.ZERO
	var now: float = 0.0
	var length: int = 0
	for i: int in range(start, mini(start + cycle * 2, down.size())):
		if down[i] == 0:
			now = 0.0
			length = 0
			continue
		now += moved[i]
		length += 1
		if length > cycle:
			now -= moved[i - cycle]
		if now > worst.x:
			worst = Vector2(now, mini(length, cycle))
	return worst


func _share(down: PackedByteArray, start: int, cycle: int) -> float:
	var total: int = 0
	for i: int in range(start, start + cycle):
		total += down[i]
	return float(total) / cycle


func _bars(down: PackedByteArray, start: int, cycle: int) -> Array[Array]:
	var out: Array[Array] = []
	var from: int = -1
	for i: int in cycle * 2 + 1:
		var on: bool = i < cycle * 2 and down[start + i] == 1
		if on and from < 0:
			from = i
		elif not on and from >= 0:
			out.append([float(from) / cycle, float(i) / cycle])
			from = -1
	return out


func _down(contact: Array[PackedByteArray], start: int, cycle: int) -> Array[float]:
	var out: Array[float] = []
	out.resize(contact.size() + 1)
	out.fill(0.0)
	for i: int in cycle:
		var count: int = 0
		for paw: PackedByteArray in contact:
			count += paw[start + i]
		out[count] += 1.0 / cycle
	return out
