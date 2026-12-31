class_name VillageHomes
## The shapes of Bearville's homes and the lodge: igloos of tapering snow
## blocks with a plank door in an entrance tunnel, and houses with ice-block
## walls, timber doors, windows and gables, and a snowed-in roof. Pure math.
## Must NOT create nodes.

const COURSE: float = 0.3  # height (m) of a row of wall blocks
const WALL: float = 0.3  # how thick (m) walls are

## Half size (x, z) and wall height (m) of the ice house and the lodge.
const HOUSE: Vector2 = Vector2(1.3, 1.1)
const HOUSE_WALL: float = 1.95
const LODGE: Vector2 = Vector2(2.5, 1.4)
const LODGE_WALL: float = 2.25


## An igloo of `radius` with a tunnel `length` long in front.
static func igloo(p: VillageParts, radius: float, length: float) -> void:
	dome(p, Vector3.ZERO, radius, 0.62)
	tunnel(p, radius, length)
	for side: float in ([-1.0, 1.0] if radius > 1.5 else [1.0]):
		var turn: Basis = Basis(Vector3.UP, side * 0.95) * Basis(Vector3.RIGHT, -0.5)  # leans with the wall
		p.window(turn * Vector3(0.0, 0.0, radius + 0.16), radius * 0.28, radius * 0.26, turn)
	p.drifts(Vector2(radius, radius) * 1.04, true)
	# Wind-packed snow on the lee side of the crown.
	crown_snow(p, Vector3(-0.04, radius * 0.96, -0.08), radius * 0.95)


## A round cap of snow `wide` m across, thickest in the middle.
static func crown_snow(p: VillageParts, at: Vector3, wide: float) -> void:
	for i: int in 3:
		p.snow_on(Vector3(wide, 0.26, wide * 0.55), at, Basis(Vector3.UP, i * PI / 3.0))
	p.snow_on(Vector3(wide * 0.6, 0.3, wide * 0.6), at + Vector3.UP * 0.07, Basis(Vector3.UP, 0.4))


## A dome of leaning, tapering blocks laid in rings, with a gap `gate` m to
## each side of the doorway at +z (0 = none).
static func dome(p: VillageParts, centre: Vector3, radius: float, gate: float) -> void:
	var rings: int = maxi(4, roundi(radius * PI * 0.5 / 0.34))
	var step: float = PI * 0.5 / rings
	for i: int in rings:
		var phi: float = (i + 0.5) * step
		var ring_r: float = radius * cos(phi)
		var y: float = radius * sin(phi)
		var count: int = maxi(4, roundi(TAU * ring_r / 0.56))
		for j: int in count:
			var theta: float = (j + 0.5 * (i % 2) + 0.17 * i) / count * TAU
			var outward: Vector3 = Vector3(sin(theta), 0.0, cos(theta))
			if gate > 0.0 and y < 0.95 and outward.z > 0.0 and absf(outward.x * ring_r) < gate - 0.12:
				continue
			var basis: Basis = Basis(Vector3.UP, theta) * Basis(Vector3.RIGHT, -phi)
			# Wide enough to reach the next one at the lower edge of the ring.
			var wide: float = TAU * radius * cos(maxf(phi - step * 0.35, 0.0)) / count
			p.block(Vector3(wide * 1.0, radius * step * 1.06, 0.26), centre + outward * ring_r + Vector3.UP * y, basis)
	p.block(Vector3(0.5, 0.2, 0.5), centre + Vector3.UP * (radius + 0.01), Basis(Vector3.UP, 0.4))


## The entrance in front of a dome: arches of blocks, and a round-topped
## plank door set back in the last one.
static func tunnel(p: VillageParts, radius: float, length: float) -> void:
	var from: float = radius - 0.3
	var arcs: int = maxi(2, roundi((length + 0.3) / 0.34))
	var wide: float = 0.56
	for a: int in arcs:
		var z: float = from + (a + 0.5) * (length + 0.3) / arcs
		for k: int in 7:
			var angle: float = PI * (k + 0.5) / 7.0
			var at: Vector3 = Vector3(cos(angle) * wide, sin(angle) * (wide + 0.32), z)
			p.block(Vector3(0.24, 0.40, (length + 0.3) / arcs * 1.02), at, Basis(Vector3.BACK, angle))
	var front: float = from + length + 0.3
	for i: int in 5:
		var x: float = (i - 2) * 0.18
		var high: float = 0.74 * sqrt(1.0 - pow(x / 0.56, 2.0)) + 0.02
		p.wood(Vector3(0.172, high, 0.06), Vector3(x, high * 0.5, front - 0.16))
	for y: float in [0.2, 0.52]:
		p.wood(Vector3(0.72, 0.08, 0.04), Vector3(0.0, y, front - 0.12))
	p.wood(Vector3(0.03, 0.12, 0.05), Vector3(0.24, 0.38, front - 0.1))
	p.snow_on(Vector3(0.95, 0.17, length + 0.1), Vector3(0.0, wide + 0.40, front - length * 0.5 - 0.02))
	for side: float in [-1.0, 1.0]:
		p.snow_on(Vector3(0.42, 0.34, length + 0.3), Vector3(side * 0.82, 0.04, front - length * 0.5))
	p.lamps.append(Vector3(0.74, 0.78, front + 0.1))
	p.beam(Vector3(0.60, 0.98, front - 0.1), Vector3(0.76, 0.98, front + 0.12), 0.05, 0.05)


## The small house: a door between two windows and one chimney.
static func house(p: VillageParts) -> void:
	walls(p, HOUSE, HOUSE_WALL, 0.42, 1.5, [Vector3(0.86, 1.05, 0.5)])
	p.door(Vector3(0.0, 0.0, HOUSE.y - 0.02), 0.72, 1.5)
	p.pitched_roof(Vector3.UP * HOUSE_WALL, HOUSE, 0.98)
	_hood(p, HOUSE.y, 1.78, 0.62)
	p.chimney(Vector3(0.75, HOUSE_WALL + 0.35, -0.45), 0.95)
	p.lamps.append(Vector3(0.62, 1.42, HOUSE.y + 0.26))
	p.drifts(HOUSE + Vector2.ONE * 0.16, false, 12)
	_wood_pile(p, Vector3(-HOUSE.x - 0.34, 0.0, -0.3))


## The lodge: twice as wide, a double door under its sign, four windows, two chimneys.
static func lodge(p: VillageParts) -> void:
	walls(p, LODGE, LODGE_WALL, 0.62, 1.62, [Vector3(0.92, 1.15, 0.42), Vector3(2.1, 1.15, 0.46)])
	for side: float in [-1.0, 1.0]:
		p.door(Vector3(side * 0.27, 0.0, LODGE.y - 0.02), 0.5, 1.6)
	p.pitched_roof(Vector3.UP * LODGE_WALL, LODGE, 1.3, Vector2(0.32, 0.42))
	for x: float in [-1.6, 1.6]:
		p.chimney(Vector3(x, LODGE_WALL + 0.5, -0.5), 1.25, 0.42)
	for x: float in [-0.82, 0.82]:
		p.lamps.append(Vector3(x, 1.72, LODGE.y + 0.3))
	p.drifts(LODGE + Vector2.ONE * 0.18, false, 16)
	_wood_pile(p, Vector3(-LODGE.x - 0.36, 0.0, -0.4))


## Ice-block walls in running bond with timber corner posts, a sill and a top
## beam; a doorway `door_half` to each side of the middle of +z and
## `door_high` tall; windows at x = +-`at.x`, height `at.y`, `at.z` wide.
static func walls(p: VillageParts, half: Vector2, high: float, door_half: float, door_high: float, windows: Array[Vector3]) -> void:
	var courses: int = roundi(high / COURSE)
	var course: float = high / courses
	for c: int in courses:
		var y: float = (c + 0.5) * course
		for side: int in 4:
			var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
			var along: float = half.x if side % 2 == 0 else half.y
			var out: float = (half.y if side % 2 == 0 else half.x) - WALL * 0.5
			var gaps: Array[Vector2] = []  # from, to: left open in this course
			if side == 0 and y < door_high + 0.05:
				gaps.append(Vector2(-door_half, door_half))
			var holes: Array[Vector3] = []
			if side == 0:
				for w: Vector3 in windows:
					holes.append(w)
					holes.append(Vector3(-w.x, w.y, w.z))
			elif side % 2 == 1:
				holes.append(Vector3(0.0, windows[0].y, windows[0].z))
			for w: Vector3 in holes:
				if absf(y - w.y) < 0.33 + course * 0.35:
					gaps.append(Vector2(w.x - w.z * 0.5, w.x + w.z * 0.5))
			_row(p, turn, along, out, y, course, c, gaps)
			if c == 0:
				for w: Vector3 in holes:
					p.window(turn * Vector3(w.x, w.y, out + WALL * 0.5 - 0.06), w.z, 0.66, turn)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			p.wood(Vector3(0.15, high + 0.05, 0.15), Vector3(x * half.x, (high + 0.05) * 0.5, z * half.y))
	for side: float in [-1.0, 1.0]:
		p.wood(Vector3(half.x * 2.0 + 0.3, 0.14, 0.14), Vector3(0.0, high - 0.02, side * half.y))
		p.wood(Vector3(0.14, 0.14, half.y * 2.0 + 0.3), Vector3(side * half.x, high - 0.02, 0.0))


# One row of blocks along a wall from -along to along, left open at `gaps`.
static func _row(p: VillageParts, turn: Basis, along: float, out: float, y: float, high: float, course: int, gaps: Array[Vector2]) -> void:
	gaps.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var from: float = -along
	for gap: Vector2 in gaps + ([Vector2(along, along)] as Array[Vector2]):
		var length: float = gap.x - from
		if length > 0.05:
			var x: float = from
			var next: float = 0.3 if course % 2 == 0 else 0.56  # running bond
			while x < gap.x - 0.02:
				var wide: float = minf(next, gap.x - x)
				if gap.x - x - wide < 0.14:
					wide = gap.x - x
				p.block(Vector3(wide, high, WALL), turn * Vector3(x + wide * 0.5, 0.0, out) + Vector3.UP * y, turn)
				x += wide
				next = 0.56
		from = gap.y


# A little roof on two brackets over a door at `z`.
static func _hood(p: VillageParts, z: float, y: float, half: float) -> void:
	for side: float in [-1.0, 1.0]:
		p.beam(Vector3(side * (half - 0.08), y - 0.42, z + 0.02), Vector3(side * (half - 0.08), y - 0.04, z + 0.4), 0.06, 0.06)
	var turn: Basis = Basis(Vector3.RIGHT, 0.35)
	p.wood(Vector3(half * 2.0, 0.05, 0.62), Vector3(0.0, y, z + 0.26), turn)
	p.snow_on(Vector3(half * 2.0 + 0.02, 0.15, 0.6), Vector3(0.0, y + 0.09, z + 0.27), turn)
	p.hang_icicles(Vector3(-half, y - 0.12, z + 0.54), Vector3(half, y - 0.12, z + 0.54), 0.11, 0.22)


# Split logs stacked against a side wall, with snow on top.
static func _wood_pile(p: VillageParts, foot: Vector3) -> void:
	for row: int in 4:
		for i: int in 6 - row % 2:
			p.wood(Vector3(0.36, 0.13, 0.13), foot + Vector3(0.02 * (i % 2), 0.075 + row * 0.13, -0.36 + (i + 0.5 * (row % 2)) * 0.145),
					Basis(Vector3.RIGHT, i * 0.7 + row))
	p.snow_on(Vector3(0.42, 0.14, 0.95), foot + Vector3(0.0, 0.62, 0.0))
