class_name VillageTall
## The shapes of Bearville's tall buildings and its stadium, which the bear
## builds from Blue Ice and deeper (Avery: skyscrapers and a stadium once it
## has the lower levels of ice). Same rules as VillageBuildings, which hands
## these kinds on to here: door toward +z. Pure
## math. Must NOT create nodes.

## Building ids, lowest first; the stadium is wide instead of tall.
const KINDS: Array[StringName] = [&"townhouse", &"apartments", &"clock_tower", &"high_rise",
		&"skyscraper", &"crystal_tower", &"frost_spire", &"stadium"]
## Half size (x, z) of each building's ground floor (none = round).
const HALF: Dictionary[StringName, Vector2] = {
	&"townhouse": Vector2(1.45, 1.35), &"apartments": Vector2(2.6, 1.9), &"clock_tower": Vector2(1.4, 1.4),
	&"high_rise": Vector2(2.4, 2.2), &"skyscraper": Vector2(3.0, 2.8), &"frost_spire": Vector2(3.3, 3.3)}
## Radius (m) of the circle each building stands in.
const FOOTPRINT: Dictionary[StringName, float] = {
	&"townhouse": 2.1, &"apartments": 3.8, &"clock_tower": 2.9, &"high_rise": 3.4,
	&"skyscraper": 4.3, &"crystal_tower": 3.9, &"frost_spire": 4.8, &"stadium": 9.8}
## Height (m) of each building's highest block.
const HEIGHT: Dictionary[StringName, float] = {
	&"townhouse": 8.8, &"apartments": 12.6, &"clock_tower": 18.8, &"high_rise": 20.8,
	&"skyscraper": 37.4, &"crystal_tower": 39.0, &"frost_spire": 50.2, &"stadium": 6.0}
## Height (m) of the clock faces' middle on the clock tower.
const CLOCK_Y: float = 13.3
## The stadium: half size (x, z) of the ice in the middle, how far out the
## stands reach, their steps, and the half angle (radians) of the way in at +z.
const RINK: Vector2 = Vector2(5.6, 3.8)
const STANDS_DEEP: float = 3.4
const STEPS: int = 4
const STEP_HIGH: float = 0.6
const GATE: float = 0.24
const STADIUM_SIDES: int = 36


## A point of the stadium `out` metres outside the edge of its rink, `angle`
## (radians) round it from the way in.
static func stadium_point(angle: float, out: float) -> Vector3:
	return Vector3(sin(angle) * (RINK.x + out), 0.0, cos(angle) * (RINK.y + out))


## True if `angle` (radians) round the stadium is in its way in.
static func in_gate(angle: float) -> bool:
	return absf(wrapf(angle, -PI, PI)) < GATE


## Everything a building of kind `kind` is made of (not in order yet).
static func build(kind: StringName) -> VillageStoreys:
	var s: VillageStoreys = VillageStoreys.new()
	match kind:
		&"townhouse":
			_townhouse(s)
		&"apartments":
			_apartments(s)
		&"clock_tower":
			_clock_tower(s)
		&"high_rise":
			_high_rise(s)
		&"skyscraper":
			_stepped(s, [8, 4, 2], [HALF[kind], Vector2(2.2, 2.0), Vector2(1.4, 1.3)], [Vector2i(5, 4), Vector2i(3, 3), Vector2i(2, 2)], 3.4)
		&"frost_spire":
			_stepped(s, [8, 6, 3, 1], [HALF[kind], Vector2(2.5, 2.5), Vector2(1.7, 1.7), Vector2(1.0, 1.0)],
					[Vector2i(5, 5), Vector2i(4, 4), Vector2i(3, 3), Vector2i(1, 1)], 6.6)
			for x: float in [-1.0, 1.0]:  # crystals on the corners of the first step
				for z: float in [-1.0, 1.0]:
					s.crystal(Vector3(x * 2.95, 8 * VillageStoreys.STOREY, z * 2.95), 0.8, 3.0, 4)
		&"crystal_tower":
			var top: float = s.round_tower(14, 12, func(share: float) -> float:
				return 3.3 * (0.92 + 0.45 * share - 0.95 * share * share), true)
			s.crystal(Vector3.UP * top, 3.0, 5.4, 7)
		&"stadium":
			_stadium(s)
	if kind != &"stadium":
		var half: Vector2 = HALF[kind] if HALF.has(kind) else Vector2(3.1, 3.1)
		s.drifts(half + Vector2.ONE * 0.36, not HALF.has(kind), 18)
	return s


# Three storeys with a stepped gable at the front and back.
static func _townhouse(s: VillageStoreys) -> void:
	var half: Vector2 = HALF[&"townhouse"]
	var top: float = s.square(Vector3.ZERO, half, 3, Vector2i(3, 2), true)
	for i: int in 4:
		var wide: float = half.x * 2.0 * (1.0 - i * 0.25) + 0.3
		s.block(Vector3(wide, 0.4, half.y * 2.0 + (0.5 if i % 2 == 0 else 0.3)), Vector3(0.0, top + (i + 0.5) * 0.4, 0.0))
		for side: float in [-1.0, 1.0]:  # snow on each step of the gable
			s.snow_on(Vector3(half.x * 0.27, 0.16, half.y * 2.0 + 0.4), Vector3(side * (wide * 0.5 - half.x * 0.12), top + (i + 1) * 0.4 + 0.04, 0.0))


# Five storeys with balconies on the front.
static func _apartments(s: VillageStoreys) -> void:
	var half: Vector2 = HALF[&"apartments"]
	var top: float = s.square(Vector3.ZERO, half, 5, Vector2i(5, 3), true)
	for f: int in range(1, 5):
		for x: float in [-1.56, 1.56]:
			var y: float = f * VillageStoreys.STOREY
			s.block(Vector3(1.9, 0.16, 0.8), Vector3(x, y, half.y + 0.6))
			s.wood(Vector3(1.9, 0.07, 0.09), Vector3(x, y + 0.86, half.y + 0.94))
			for i: int in 9:
				s.wood(Vector3(0.05, 0.78, 0.05), Vector3(x + (i - 4) * 0.225, y + 0.46, half.y + 0.94))
			for end: float in [-0.92, 0.92]:
				s.wood(Vector3(0.05, 0.07, 0.7), Vector3(x + end, y + 0.86, half.y + 0.62))
				s.beam(Vector3(x + end * 0.9, y - 0.5, half.y + 0.3), Vector3(x + end * 0.9, y - 0.08, half.y + 0.85), 0.08, 0.08)
			s.snow_on(Vector3(1.9, 0.08, 0.12), Vector3(x, y + 0.92, half.y + 0.94))
			s.snow_on(Vector3(1.8, 0.13, 0.5), Vector3(x, y + 0.12, half.y + 0.6))
	s.roof(Vector3.UP * top, half)


# A slim shaft, a clock room that sticks out over it, and a pointed roof.
static func _clock_tower(s: VillageStoreys) -> void:
	var half: Vector2 = HALF[&"clock_tower"]
	var top: float = s.square(Vector3.ZERO, half, 5, Vector2i(3, 3), true)
	var room: float = half.x * 2.0 + 0.8
	for c: int in 5:
		s.block(Vector3(room, 0.52, room), Vector3.UP * (top + (c + 0.5) * 0.52))
	var y: float = top + 5 * 0.52
	s.block(Vector3(room + 0.5, 0.25, room + 0.5), Vector3.UP * (y + 0.12))
	for i: int in 7:
		var wide: float = room * (1.0 - i / 7.0)
		s.block(Vector3(wide, 0.56, wide), Vector3.UP * (y + 0.25 + (i + 0.5) * 0.56))
		s.snow_on(Vector3(wide + 0.04, 0.12, wide + 0.04), Vector3.UP * (y + 0.27 + (i + 1.0) * 0.56))


# Eight storeys and a flat roof with an igloo on it.
static func _high_rise(s: VillageStoreys) -> void:
	var half: Vector2 = HALF[&"high_rise"]
	var top: float = s.square(Vector3.ZERO, half, 8, Vector2i(5, 4), true)
	s.roof(Vector3.UP * top, half)
	var igloo: Transform3D = Transform3D(Basis(), Vector3.UP * (top + 0.2))
	var on_top: VillageParts = VillageParts.new()
	VillageHomes.igloo(on_top, 1.25, 0.55)
	for b: Transform3D in on_top.blocks:
		s.blocks.append(igloo * b)
	for b: Transform3D in on_top.timber:
		s.timber.append(igloo * b)
	for b: Transform3D in on_top.panes:
		s.panes.append(igloo * b)


# A skyscraper that steps in on its way up, with a crystal on top.
static func _stepped(s: VillageStoreys, floors: Array[int], halves: Array[Vector2], bays: Array[Vector2i], crown: float) -> void:
	var y: float = 0.0
	for i: int in floors.size():
		y = s.square(Vector3.UP * y, halves[i], floors[i], bays[i], i == 0)
		s.roof(Vector3.UP * y, halves[i])
	var last: Vector2 = halves[halves.size() - 1]
	s.crystal(Vector3.UP * (y + 0.2), last.x * 1.5, crown, 7)


# Steps of seats round a rink, an outer wall with openings, a gate at +z.
static func _stadium(s: VillageStoreys) -> void:
	for ix: int in range(-2, 3):  # the ice in the middle, in big slabs
		var wide: float = RINK.x * 2.0 / 5.0
		var x: float = ix * wide
		var deep: float = RINK.y * 2.0 * sqrt(maxf(1.0 - pow(x / (RINK.x + 0.6), 2.0), 0.1))
		s.block(Vector3(wide * 0.98, 0.08, deep), Vector3(x, 0.04, 0.0))
	for j: int in STADIUM_SIDES:
		var from: float = TAU * j / STADIUM_SIDES
		var to: float = TAU * (j + 1) / STADIUM_SIDES
		if in_gate((from + to) * 0.5):
			continue
		s.wall(stadium_point(from, 0.0), stadium_point(to, 0.0), 0.6, 0.16)  # the boards
		for i: int in STEPS:
			var out: float = 0.75 + (i + 0.5) * (STANDS_DEEP - 0.6) / STEPS
			s.wall(stadium_point(from, out), stadium_point(to, out), (i + 1) * STEP_HIGH, (STANDS_DEEP - 0.6) / STEPS * 1.05, STEP_HIGH)
			var seat: Vector3 = (stadium_point(from, out) + stadium_point(to, out)) * 0.5 + Vector3.UP * ((i + 1) * STEP_HIGH + 0.06)
			var turn: Basis = Basis(Vector3.UP, _along(stadium_point(from, out), stadium_point(to, out)))
			s.wood(Vector3(stadium_point(from, out).distance_to(stadium_point(to, out)) * 0.94, 0.07, 0.26), seat, turn)
		var edge: float = STANDS_DEEP + 0.4
		if j % 3 == 0:  # an opening in the outer wall
			s.wall(stadium_point(from, edge), stadium_point(to, edge), 1.2, 0.5)
		else:
			s.wall(stadium_point(from, edge), stadium_point(to, edge), 4.2, 0.5)
		s.block(Vector3(stadium_point(from, edge).distance_to(stadium_point(to, edge)) * 1.04, 0.35, 0.75),
				stadium_point((from + to) * 0.5, edge) + Vector3.UP * 4.37,
				Basis(Vector3.UP, _along(stadium_point(from, edge), stadium_point(to, edge))))
		if j % 4 != 1:
			s.snow_on(Vector3(1.9, 0.2, 0.7), stadium_point((from + to) * 0.5, edge) + Vector3.UP * 4.6,
					Basis(Vector3.UP, _along(stadium_point(from, edge), stadium_point(to, edge))))
		s.snow_on(Vector3(2.2, 0.55, 0.9), stadium_point((from + to) * 0.5, edge + 0.3) + Vector3.UP * 0.05,
				Basis(Vector3.UP, _along(stadium_point(from, edge), stadium_point(to, edge))))
	for side: float in [-1.0, 1.0]:  # gate posts
		var post: Vector3 = stadium_point(side * (GATE + 0.05), STANDS_DEEP + 0.4)
		s.wall(post + Vector3.LEFT * 0.5, post + Vector3.RIGHT * 0.5, 5.4, 1.0)
	var lintel: Vector3 = stadium_point(0.0, STANDS_DEEP + 0.4)
	s.block(Vector3(6.0, 0.6, 1.1), lintel + Vector3.UP * 5.7)
	s.snow_on(Vector3(5.8, 0.25, 1.05), lintel + Vector3.UP * 6.05)


static func _along(from: Vector3, to: Vector3) -> float:
	return atan2(-(to.z - from.z), to.x - from.x)
