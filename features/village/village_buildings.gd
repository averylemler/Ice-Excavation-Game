class_name VillageBuildings
## The shapes of Bearville's buildings, as lists of ice blocks. Each block is
## a Transform3D for a 1 m cube (scaled to the block's size), in the
## building's own space: y up, the door facing +z (the street). Blocks are
## listed bottom to top, so showing the first N looks like building it up.
## Pure math. Must NOT create nodes.

## Building ids. Homes: igloo, big_igloo, ice_house. Special buildings:
## fire_pit, town_square, ice_tower, lodge, great_hall (tower: an older,
## smaller tower kept for old saves). The rest are the tall buildings and the
## stadium, whose shapes are in VillageTall.
const KINDS: Array[StringName] = [&"igloo", &"big_igloo", &"ice_house", &"fire_pit", &"town_square",
		&"ice_tower", &"lodge", &"great_hall", &"tower", &"townhouse", &"apartments", &"clock_tower",
		&"high_rise", &"skyscraper", &"crystal_tower", &"frost_spire", &"stadium"]
## Homes (a bear family may move in next to one).
const HOMES: Array[StringName] = [&"igloo", &"big_igloo", &"ice_house"]
## Where posters hang on the lodge's front wall, left and right of the door
## (in the building's space; its sign is above the door).
const LODGE_POSTERS: Array[Vector3] = [Vector3(-1.5, 0.95, 1.54), Vector3(1.5, 0.95, 1.54)]
const BLOCK: Vector3 = Vector3(0.42, 0.28, 0.26)


## Blocks of a building of kind `kind`.
static func blocks(kind: StringName) -> Array[Transform3D]:
	if kind in VillageTall.KINDS:
		return VillageTall.blocks(kind)
	var out: Array[Transform3D] = []
	match kind:
		&"big_igloo":
			_dome(out, Vector3.ZERO, 1.75, true)
			_tunnel(out, 1.75, 0.8)
		&"ice_house":
			_house(out, Vector2(1.3, 1.1), 6, [Vector2(0.7, -0.35)])
		&"lodge":
			_house(out, Vector2(2.5, 1.4), 8, [Vector2(-1.6, -0.5), Vector2(1.6, -0.5)])
		&"tower":
			_tower(out, Vector3.ZERO, 0.95, 11)
		&"ice_tower":
			_tower(out, Vector3.ZERO, 1.25, 16)
			_spire(out, 16.0 * BLOCK.y + 0.3, 1.0)
		&"fire_pit":
			_fire_ring(out)
		&"town_square":
			_square(out)
		&"great_hall":
			_dome(out, Vector3.ZERO, 2.0, true)
			_tunnel(out, 2.0, 0.8)
			for x: float in [-2.3, 2.3]:
				_tower(out, Vector3(x, 0.0, -0.3), 0.55, 12)
				_spire(out, 12.0 * BLOCK.y + 0.3, 0.45, Vector3(x, 0.0, -0.3))
		_:
			_dome(out, Vector3.ZERO, 1.25, true)
			_tunnel(out, 1.25, 0.55)
	out.sort_custom(func(a: Transform3D, b: Transform3D) -> bool: return a.origin.y < b.origin.y)
	return out


## Radius (m) of the circle the building stands in (for its collision).
static func footprint(kind: StringName) -> float:
	if kind in VillageTall.KINDS:
		return VillageTall.FOOTPRINT[kind]
	match kind:
		&"big_igloo": return 1.8
		&"ice_house": return 1.6
		&"tower": return 1.0
		&"ice_tower": return 1.35
		&"lodge": return 2.6
		&"fire_pit": return 0.9
		&"town_square": return 4.0
		&"great_hall": return 2.9
	return 1.3


## Height (m) of the building's top (for the family and the collision).
static func height(kind: StringName) -> float:
	if kind in VillageTall.KINDS:
		return VillageTall.HEIGHT[kind]
	match kind:
		&"big_igloo": return 1.8
		&"ice_house": return 2.6
		&"tower": return 3.4
		&"ice_tower": return 6.0
		&"lodge": return 3.4
		&"fire_pit": return 0.6
		&"town_square": return 0.1
		&"great_hall": return 4.2
	return 1.3


# A dome of rings of blocks, each ring tilted in. Leaves a door gap at +z in
# the lowest rings when `door` is true.
static func _dome(out: Array[Transform3D], centre: Vector3, radius: float, door: bool) -> void:
	var rings: int = maxi(3, roundi(radius * PI * 0.5 / BLOCK.y))
	for i: int in rings:
		var phi: float = (float(i) + 0.5) / rings * PI * 0.5
		var ring_r: float = radius * cos(phi)
		var y: float = radius * sin(phi)
		var count: int = maxi(3, roundi(TAU * ring_r / BLOCK.x))
		for j: int in count:
			var theta: float = (float(j) + 0.5 * (i % 2)) / count * TAU
			var outward: Vector3 = Vector3(sin(theta), 0.0, cos(theta))
			if door and y < 0.75 and outward.z > 0.93:
				continue  # the doorway
			var basis: Basis = Basis.looking_at(-outward, Vector3.UP).rotated(outward.cross(Vector3.UP).normalized(), -phi)
			var size: Vector3 = Vector3(minf(BLOCK.x, TAU * ring_r / count * 1.02), BLOCK.y, BLOCK.z)
			out.append(Transform3D(basis.scaled_local(size), centre + outward * ring_r + Vector3.UP * y))
	out.append(Transform3D(Basis().scaled(Vector3(0.3, 0.12, 0.3)), centre + Vector3.UP * (radius + 0.02)))


# The low entrance tunnel in front of a dome's door.
static func _tunnel(out: Array[Transform3D], radius: float, length: float) -> void:
	var arcs: int = maxi(2, roundi(length / BLOCK.z))
	for a: int in arcs:
		var z: float = radius - 0.15 + (float(a) + 0.5) * length / arcs
		for k: int in 5:
			var ang: float = float(k) / 4.0 * PI  # half circle, 0..180 degrees
			var p: Vector3 = Vector3(cos(ang) * 0.5, sin(ang) * 0.5 + 0.12, z)
			var basis: Basis = Basis(Vector3.BACK, ang - PI * 0.5).scaled_local(Vector3(0.36, 0.22, length / arcs))
			out.append(Transform3D(basis, p))


# A square ice house (half size in x, z): brick walls with a door, a pitched
# slab roof, chimneys at the given (x, z).
static func _house(out: Array[Transform3D], half: Vector2, courses: int, chimneys: Array[Vector2]) -> void:
	for c: int in courses:
		var y: float = (float(c) + 0.5) * BLOCK.y
		var shift: float = 0.5 * BLOCK.x * (c % 2)
		for side: int in 4:
			var along_x: bool = side % 2 == 0
			var length: float = (half.x if along_x else half.y) * 2.0
			var n: int = roundi(length / BLOCK.x)
			for j: int in n:
				var t: float = -length * 0.5 + (float(j) + 0.5) * length / n + shift
				if t > length * 0.5:
					continue
				var p: Vector3
				if along_x:
					p = Vector3(t, y, half.y if side == 0 else -half.y)
				else:
					p = Vector3(half.x if side == 1 else -half.x, y, t)
				if side == 0 and absf(p.x) < 0.3 and c < 4:
					continue  # the door
				var size: Vector3 = Vector3(length / n, BLOCK.y, BLOCK.z) if along_x else Vector3(BLOCK.z, BLOCK.y, length / n)
				out.append(Transform3D(Basis().scaled(size), p))
	var top: float = courses * BLOCK.y
	for s: int in 2:  # two roof slopes, rows of slabs
		var sgn: float = 1.0 if s == 0 else -1.0
		for r: int in 4:
			var u: float = (float(r) + 0.5) / 4.0
			var rise: float = half.y * 0.82
			var p: Vector3 = Vector3(0.0, top + (1.0 - u) * rise, sgn * u * (half.y + 0.15))
			var slab: float = sqrt(rise * rise + half.y * half.y) / 4.0 + 0.06
			var basis: Basis = Basis(Vector3.RIGHT, sgn * atan2(rise, half.y)).scaled_local(Vector3(half.x * 2.0 + 0.3, 0.12, slab))
			out.append(Transform3D(basis, p))
	for at: Vector2 in chimneys:
		for k: int in 4:
			out.append(Transform3D(Basis().scaled(Vector3(0.3, 0.26, 0.3)), Vector3(at.x, top + half.y * 0.45 + k * 0.26, at.y)))


# A round tower of brick rings with gaps for windows and battlements on top.
static func _tower(out: Array[Transform3D], centre: Vector3, radius: float, courses: int) -> void:
	var count: int = maxi(6, roundi(TAU * radius / BLOCK.x))
	for c: int in courses + 1:
		var y: float = (float(c) + 0.5) * BLOCK.y
		for j: int in count:
			if c == courses and j % 2 == 1:
				continue  # battlements
			var theta: float = (float(j) + 0.5 * (c % 2)) / count * TAU
			var outward: Vector3 = Vector3(sin(theta), 0.0, cos(theta))
			if c >= courses - 4 and c < courses - 2 and j % int(count / 3.0) == 0:
				continue  # windows
			if c < 4 and outward.z > 0.9 and centre == Vector3.ZERO:
				continue  # door
			var basis: Basis = Basis.looking_at(-outward, Vector3.UP).scaled_local(
					Vector3(TAU * radius / count * 1.02, BLOCK.y, BLOCK.z))
			out.append(Transform3D(basis, centre + outward * radius + Vector3.UP * y))


# A pointed roof of shrinking rings on top of a tower.
static func _spire(out: Array[Transform3D], base_y: float, radius: float, centre: Vector3 = Vector3.ZERO) -> void:
	var rings: int = 6
	for i: int in rings:
		var r: float = radius * (1.0 - float(i) / rings)
		var count: int = maxi(4, roundi(TAU * r / BLOCK.x))
		for j: int in count:
			var theta: float = float(j) / count * TAU
			var outward: Vector3 = Vector3(sin(theta), 0.0, cos(theta))
			var basis: Basis = Basis.looking_at(-outward, Vector3.UP).scaled_local(
					Vector3(TAU * r / count * 1.05, BLOCK.y, BLOCK.z))
			out.append(Transform3D(basis, centre + outward * r + Vector3.UP * (base_y + i * BLOCK.y)))
	out.append(Transform3D(Basis().scaled(Vector3(0.18, 0.5, 0.18)), centre + Vector3.UP * (base_y + rings * BLOCK.y + 0.2)))


# Two courses of blocks in a ring around the fire (the logs and flame are
# added by VillageBuilding).
static func _fire_ring(out: Array[Transform3D]) -> void:
	for c: int in 2:
		for j: int in 10:
			var theta: float = (float(j) + 0.5 * c) / 10.0 * TAU
			var outward: Vector3 = Vector3(sin(theta), 0.0, cos(theta))
			var basis: Basis = Basis.looking_at(-outward, Vector3.UP).scaled_local(Vector3(0.42, 0.2, 0.26))
			out.append(Transform3D(basis, outward * 0.75 + Vector3.UP * (0.1 + c * 0.2)))


# Flat ice tiles paving a round square (leaving the fire pit's middle), and
# four benches facing the fire.
static func _square(out: Array[Transform3D]) -> void:
	var r: float = footprint(&"town_square")
	var step: float = 0.95
	var n: int = ceili(r / step)
	for ix: int in range(-n, n + 1):
		for iz: int in range(-n, n + 1):
			var p: Vector3 = Vector3(ix * step, 0.03, iz * step)
			var d: float = Vector2(p.x, p.z).length()
			if d > r or d < 1.15:
				continue
			out.append(Transform3D(Basis().scaled(Vector3(0.9, 0.06, 0.9)), p))
	for degrees: float in [60.0, 120.0, -60.0, -120.0]:
		var dir: Vector3 = Vector3(sin(deg_to_rad(degrees)), 0.0, cos(deg_to_rad(degrees)))
		var basis: Basis = Basis.looking_at(-dir, Vector3.UP)
		for k: int in 3:  # two legs and a seat
			var side: Vector3 = basis.x * (k - 1) * 0.55
			var leg: bool = k != 1
			out.append(Transform3D(basis.scaled_local(Vector3(0.3, 0.4, 0.4)), dir * 2.8 + side + Vector3.UP * 0.26) if leg
					else Transform3D(basis.scaled_local(Vector3(1.5, 0.14, 0.5)), dir * 2.8 + Vector3.UP * 0.52))
