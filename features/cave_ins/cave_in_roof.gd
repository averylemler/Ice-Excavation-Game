class_name CaveInRoof
## Reads the ice around a spot for cave-ins: how high the roof is, where a
## ray meets the ice, and the crack lines that spread over the roof and walls
## while it creaks. World space in and out. Pure reading of PitTerrain; the
## same answer on every PC. Must NOT change the ice.

## Cracks keep this far (m) off the ice so they are never hidden in it.
const LIFT: float = 0.03
## How far (m) each crack point is from the one before.
const CRACK_STEP: float = 0.12


## Height (m above `feet`) of the ice roof over it, or -1 if none within `max_height`.
static func height(terrain: PitTerrain, feet: Vector3, max_height: float) -> float:
	var step: float = terrain.cell_size() * 2.0
	var h: float = 1.2
	while h <= max_height:
		if terrain.sample(terrain.to_local(feet + Vector3.UP * h)) < 0.0:
			return h
		h += step
	return -1.0


## Where a ray from `from` (in the air) along `dir` meets the ice, or
## Vector3.INF if it starts in ice or meets none within `reach`.
static func hit(terrain: PitTerrain, from: Vector3, dir: Vector3, reach: float) -> Vector3:
	if terrain.sample(terrain.to_local(from)) < 0.0:
		return Vector3.INF
	var step: float = terrain.cell_size() * 0.5
	var d: float = step
	while d <= reach:
		if terrain.sample(terrain.to_local(from + dir * d)) < 0.0:
			return from + dir * (d - step)
		d += step
	return Vector3.INF


## Jagged crack lines around `spot`: `count` over the roof, spreading out from
## above it, and `count` down the walls. Each is a list of world points in the
## order the crack grows. Seeded by the spot: every PC draws the same ones.
static func cracks(terrain: PitTerrain, spot: Vector3, max_height: float, count: int) -> Array[PackedVector3Array]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(spot.snapped(Vector3.ONE * 0.1))
	var out: Array[PackedVector3Array] = []
	for i: int in count:
		var heading: float = TAU * (i + rng.randf_range(-0.25, 0.25)) / count
		_add(out, _roof_crack(terrain, spot, max_height, heading, rng))
		_add(out, _wall_crack(terrain, spot, max_height, heading + 0.3, rng))
	return out


static func _add(out: Array[PackedVector3Array], line: PackedVector3Array) -> void:
	if line.size() >= 2:
		out.append(line)


static func _roof_crack(terrain: PitTerrain, spot: Vector3, max_height: float, heading: float,
		rng: RandomNumberGenerator) -> PackedVector3Array:
	var line: PackedVector3Array = PackedVector3Array()
	var at: Vector3 = spot + Vector3.UP * 1.2
	for k: int in rng.randi_range(11, 18):
		var p: Vector3 = hit(terrain, at, Vector3.UP, max_height)
		if p == Vector3.INF:
			break
		line.append(p + Vector3.DOWN * LIFT)
		var turn: float = heading + rng.randf_range(-1.1, 1.1)
		at += Vector3(cos(turn), 0.0, sin(turn)) * CRACK_STEP
	return line


# Straight out from chest height to the wall, then down it in a zigzag.
static func _wall_crack(terrain: PitTerrain, spot: Vector3, max_height: float, heading: float,
		rng: RandomNumberGenerator) -> PackedVector3Array:
	var line: PackedVector3Array = PackedVector3Array()
	var top: float = height(terrain, spot, max_height)
	var y: float = (top if top > 0.0 else 2.4) - 0.2
	var stop: float = y * rng.randf_range(0.2, 0.55)
	while y > stop:
		var turn: float = heading + rng.randf_range(-0.09, 0.09)
		var dir: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		var p: Vector3 = hit(terrain, spot + Vector3.UP * y, dir, 3.0)
		if p == Vector3.INF:
			break
		line.append(p - dir * LIFT)
		y -= CRACK_STEP
	return line
