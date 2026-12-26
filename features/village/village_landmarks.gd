class_name VillageLandmarks
## The shapes of Bearville's first special buildings: the fire pit, the paved
## square with its benches, the ice tower and the great hall. Pure math. Must
## NOT create nodes.

const COURSE: float = 0.32
## The ice tower's radius (m) and rows of blocks.
const TOWER: float = 1.2
const TOWER_ROWS: int = 14


## Two rings of rough ice stones, with stacked logs in the middle.
static func fire_pit(p: VillageParts) -> void:
	for c: int in 2:
		for j: int in 11:
			var turn: Basis = Basis(Vector3.UP, (j + 0.5 * c) / 11.0 * TAU)
			var wide: float = 0.41 - c * 0.03 + 0.05 * sin(j * 5.1 + c)
			p.block(Vector3(wide, 0.23, 0.3 - c * 0.04), turn * Vector3(0.0, 0.12 + c * 0.21, 0.72 - c * 0.03), turn)
	for k: int in 6:
		var turn: Basis = Basis(Vector3.UP, k / 6.0 * TAU + 0.3)
		p.beam(turn * Vector3(0.0, 0.05, 0.46), turn * Vector3(0.02, 0.52, 0.05), 0.12, 0.12)
	for k: int in 3:
		var turn: Basis = Basis(Vector3.UP, k * 1.1)
		p.beam(turn * Vector3(-0.4, 0.09, 0.0), turn * Vector3(0.4, 0.09, 0.0), 0.14, 0.14)
	p.drifts(Vector2.ONE * 0.88, true, 9)


## Rings of paving slabs round the fire, benches of split logs on ice blocks,
## and swept snow round the edge.
static func town_square(p: VillageParts, radius: float) -> void:
	var r: float = 1.18
	var ring: int = 0
	while r < radius - 0.3:
		var deep: float = 0.68
		var count: int = roundi(TAU * (r + deep * 0.5) / 0.95)
		for j: int in count:
			var turn: Basis = Basis(Vector3.UP, (j + 0.5 * (ring % 2)) / count * TAU)
			var wide: float = TAU * (r + deep * 0.5) / count - 0.035
			p.block(Vector3(wide, 0.09, deep - 0.035), turn * Vector3(0.0, 0.025, r + deep * 0.5), turn)
		r += deep
		ring += 1
	for degrees: float in [60.0, 120.0, -60.0, -120.0]:
		var turn: Basis = Basis(Vector3.UP, deg_to_rad(degrees))
		for x: float in [-0.55, 0.55]:
			p.block(Vector3(0.3, 0.4, 0.4), turn * Vector3(x, 0.24, 2.8), turn)
		for z: float in [-0.14, 0.03, 0.2]:
			p.wood(Vector3(1.6, 0.08, 0.16), turn * Vector3(0.0, 0.48, 2.8 + z), turn)
		p.wood(Vector3(1.6, 0.17, 0.05), turn * Vector3(0.0, 0.82, 3.06), turn * Basis(Vector3.RIGHT, 0.18))
		for x: float in [-0.6, 0.6]:
			p.wood(Vector3(0.08, 0.5, 0.06), turn * Vector3(x, 0.68, 3.05), turn * Basis(Vector3.RIGHT, 0.18))
		p.snow_on(Vector3(0.6, 0.1, 0.3), turn * Vector3(0.45, 0.54, 2.85), turn)
	for j: int in 26:
		var angle: float = (j + 0.5) / 26.0 * TAU
		if absf(wrapf(angle, -PI, PI)) < 0.35:
			continue  # the street
		var turn: Basis = Basis(Vector3.UP, angle)
		p.snow_on(Vector3(1.15, 0.2, 0.5), turn * Vector3(0.0, 0.0, radius - 0.1), turn)


## A round tower: thicker foot, narrow windows, a lookout that sticks out on
## brackets, battlements, and a shingled cone roof.
static func ice_tower(p: VillageParts) -> void:
	_round_wall(p, Vector3.ZERO, TOWER, TOWER_ROWS, 15, 0.42, 1.75)
	p.door(Vector3(0.0, 0.0, TOWER + 0.14), 0.7, 1.65)
	var top: float = TOWER_ROWS * COURSE
	for y: float in [1.45, 2.75]:
		for k: int in 3:
			var turn: Basis = Basis(Vector3.UP, (k + (0.5 if y < 2.0 else 0.0)) / 3.0 * TAU)
			p.window(turn * Vector3(0.0, y + 0.35, TOWER + 0.13), 0.3, 0.7, turn)
	for j: int in 14:  # brackets, the lookout's ring, and its battlements
		var turn: Basis = Basis(Vector3.UP, j / 14.0 * TAU)
		p.beam(turn * Vector3(0.0, top - 0.5, TOWER + 0.08), turn * Vector3(0.0, top - 0.06, TOWER + 0.3), 0.09, 0.1)
		p.block(Vector3(0.62, 0.22, 0.5), turn * Vector3(0.0, top + 0.05, TOWER + 0.1), turn)
		if j % 2 == 0:
			p.block(Vector3(0.42, 0.42, 0.22), turn * Vector3(0.0, top + 0.36, TOWER + 0.22), turn)
			p.snow_on(Vector3(0.44, 0.1, 0.25), turn * Vector3(0.0, top + 0.6, TOWER + 0.22), turn)
	_round_wall(p, Vector3.UP * (top + 0.14), 0.86, 3, 11, 0.0, 0.0)
	cone_roof(p, Vector3.UP * (top + 1.1), 1.16, 1.9)
	p.lamps.append(Vector3(0.62, 1.5, TOWER + 0.3))
	p.drifts(Vector2.ONE * (TOWER + 0.16), true, 9)


## A big dome with a porch, a ring of windows, and a slim tower on each side.
static func great_hall(p: VillageParts) -> void:
	VillageHomes.dome(p, Vector3.ZERO, 2.0, 0.8)
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(side * 2.3, 0.0, -0.3)
		_round_wall(p, foot, 0.52, 12, 8, 0.0, 0.0)
		p.window(foot + Vector3(0.0, 2.75, 0.62), 0.28, 0.6)
		cone_roof(p, foot + Vector3.UP * 12.0 * COURSE, 0.78, 1.5)
		for z: float in [1.95, 2.55]:  # the porch
			p.wood(Vector3(0.16, 1.9, 0.16), Vector3(side * 0.85, 0.95, z))
		var turn: Basis = Basis(Vector3.UP, side * 0.85) * Basis(Vector3.RIGHT, -0.48)
		p.window(turn * Vector3(0.0, 0.0, 2.16), 0.5, 0.55, turn)
	for x: int in 2:
		for c: int in 6:
			var side: float = -1.0 if x == 0 else 1.0
			p.block(Vector3(0.28, 0.31, 0.95), Vector3(side * 0.72, (c + 0.5) * 0.31, 1.85))
	p.door(Vector3(0.0, 0.0, 2.2), 1.1, 1.7)
	# The porch roof, ridge along z.
	for side: float in [-1.0, 1.0]:
		var turn: Basis = Basis(Vector3.BACK, -side * 0.6)
		var at: Vector3 = Vector3(side * 0.52, 2.2, 2.05)
		p.wood(Vector3(1.3, 0.06, 1.5), at, turn)
		p.snow_on(Vector3(1.28, 0.2, 1.5), at + turn * Vector3(0.0, 0.13, 0.0), turn)
		p.lamps.append(Vector3(side * 0.85, 1.55, 2.78))
		p.hang_icicles(Vector3(side * 1.05, 1.82, 1.4), Vector3(side * 1.05, 1.82, 2.75), 0.12, 0.3)
	for i: int in 6:
		var x: float = (i - 2.5) * 0.27
		var high: float = 0.62 * (1.0 - absf(x) / 0.95)
		p.wood(Vector3(0.26, high, 0.06), Vector3(x, 1.88 + high * 0.5, 2.68))
	p.wood(Vector3(1.9, 0.14, 0.14), Vector3(0.0, 1.88, 2.62))
	VillageHomes.crown_snow(p, Vector3(-0.05, 1.96, -0.15), 1.7)
	p.drifts(Vector2.ONE * 2.1, true, 14)


## A cone of lapped shingles from `base` up to a point, with snow and icicles.
static func cone_roof(p: VillageParts, base: Vector3, radius: float, high: float) -> void:
	var rows: int = roundi(high / 0.24)
	var lean: float = atan2(radius, high)
	for i: int in rows:
		var share: float = (i + 0.5) / rows
		var r: float = radius * (1.0 - share)
		var count: int = maxi(6, roundi(TAU * r / 0.3))
		for j: int in count:
			var turn: Basis = Basis(Vector3.UP, (j + 0.5 * (i % 2)) / count * TAU)
			p.wood(Vector3(TAU * r / count * 1.12, high / rows / cos(lean) * 1.35, 0.05),
					base + turn * Vector3(0.0, high * share, r), turn * Basis(Vector3.RIGHT, -lean + 0.09))
	for i: int in 4:  # snow in rows, thinner toward the eaves and ragged at its edge
		for j: int in 9:
			var turn: Basis = Basis(Vector3.UP, (j + 0.5 * (i % 2)) / 9.0 * TAU)
			var down: float = 0.16 + i * 0.16 + (0.05 * sin(j * 2.7) if i == 3 else 0.0)
			var r: float = radius * (down + 0.08)
			p.snow_on(Vector3(TAU * r / 9.0 * 1.35, high / cos(lean) * 0.26, 0.16), base + turn * Vector3(0.0, high * (1.0 - down), radius * down + 0.04),
					turn * Basis(Vector3.RIGHT, -lean))
	p.wood(Vector3(0.09, 0.5, 0.09), base + Vector3.UP * (high + 0.12))
	p.snow_on(Vector3(0.3, 0.3, 0.3), base + Vector3.UP * (high - 0.02))
	for j: int in 10:
		var a: Vector3 = base + Basis(Vector3.UP, j / 10.0 * TAU) * Vector3(0.0, -0.03, radius + 0.02)
		var b: Vector3 = base + Basis(Vector3.UP, (j + 1) / 10.0 * TAU) * Vector3(0.0, -0.03, radius + 0.02)
		p.hang_icicles(a, b, 0.14, 0.34)


# Rows of blocks round a circle, the lowest two wider; a doorway at +z
# `gate` to each side and `gate_high` tall.
static func _round_wall(p: VillageParts, centre: Vector3, radius: float, rows: int, count: int, gate: float, gate_high: float) -> void:
	for c: int in rows:
		var r: float = radius + (0.09 if c < 2 and centre.y < 0.1 else 0.0)
		for j: int in count:
			var angle: float = (j + 0.5 * (c % 2)) / count * TAU
			var turn: Basis = Basis(Vector3.UP, angle)
			var y: float = (c + 0.5) * COURSE
			if gate > 0.0 and cos(angle) > 0.0 and absf(sin(angle)) * r < gate and y < gate_high:
				continue
			p.block(Vector3(TAU * r / count * 1.03, COURSE, 0.3), centre + turn * Vector3(0.0, y, r - 0.05), turn)
