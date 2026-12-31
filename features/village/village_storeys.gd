class_name VillageStoreys
extends VillageParts
## Stacks storeys of ice blocks into a tall building: piers, sills and floor
## bands with a window in every bay, square or round, snow and icicles on the bands,
## plus the front doors, roofs, crowns and steps that go with them.
## VillageTall says what goes where. Pure math, no nodes.

## Height (m) of one storey (a bear is 1.9 m tall).
const STOREY: float = 2.4
## Width and depth (m) of the piers between the windows, and the heights of
## the sill under a window and the band over it.
const PIER: float = 0.42
const SILL: float = 0.8
const BAND: float = 0.28
## Half the width (m) of a front door's gap.
const DOOR_HALF: float = 0.55
## Icicles and window sills are only on the lowest storeys, where you can see them.
const ICY_FLOORS: int = 3

## `floors` storeys of a square building of half size `half` (x, z) standing
## on `base` (the middle of its floor), with `bays` windows along x and z.
## `door` leaves a doorway in the middle of the +z side. Returns the top (y).
func square(base: Vector3, half: Vector2, floors: int, bays: Vector2i, door: bool = false) -> float:
	for f: int in floors:
		var y: float = base.y + f * STOREY
		for side: int in 4:
			var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
			var along: float = (half.x if side % 2 == 0 else half.y) * 2.0
			var out: float = half.y if side % 2 == 0 else half.x
			var n: int = bays.x if side % 2 == 0 else bays.y
			var foot: Vector3 = Vector3(base.x, y, base.z)
			for j: int in n:
				var x: float = -along * 0.5 + along * j / n
				_pier(foot + turn * Vector3(x, 0.0, out), turn)
				var middle: float = x + along * 0.5 / n
				if door and f == 0 and side == 0 and absf(middle) < DOOR_HALF:
					continue
				_window(foot + turn * Vector3(middle, 0.0, out), turn, along / n - PIER)
			block(Vector3(along + PIER + 0.12, BAND, PIER + 0.12), foot + turn * Vector3(0.0, STOREY - BAND * 0.5, out), turn)
			var edge: Vector3 = foot + turn * Vector3(0.0, STOREY, out + 0.2)
			var corner: Vector3 = turn * Vector3(along * 0.5, 0.0, 0.0)
			snow_on(Vector3(along + 0.55, 0.13, 0.3), edge + Vector3.UP * 0.01, turn)
			if y < ICY_FLOORS * STOREY:
				hang_icicles(edge - corner + Vector3.DOWN * BAND + turn * Vector3(0.0, 0.0, 0.1), edge + corner + Vector3.DOWN * BAND + turn * Vector3(0.0, 0.0, 0.1), 0.26, 0.4)
	if door:
		entrance(base + Vector3(0.0, 0.0, half.y + PIER * 0.5))
	return base.y + floors * STOREY


## `floors` storeys of a round building with `bays` windows a storey;
## `radius_at.call(share)` is its radius at a share (0..1) of its height.
## `door` leaves a doorway at +z. Returns the top (y).
func round_tower(floors: int, bays: int, radius_at: Callable, door: bool = false) -> float:
	for f: int in floors:
		var r: float = radius_at.call((f + 0.5) / floors)
		var wide: float = TAU * r / bays
		for j: int in bays:
			var turn: Basis = Basis(Vector3.UP, TAU * j / bays)
			var half_turn: Basis = Basis(Vector3.UP, TAU * (j + 0.5) / bays)
			var foot: Vector3 = Vector3.UP * f * STOREY
			_pier(foot + half_turn * Vector3(0.0, 0.0, r), half_turn)
			block(Vector3(wide * 1.06, BAND, PIER + 0.16), foot + turn * Vector3(0.0, STOREY - BAND * 0.5, r * 0.98), turn)
			snow_on(Vector3(wide * 1.1, 0.12, 0.3), foot + turn * Vector3(0.0, STOREY + 0.01, r + 0.16), turn)
			if not (door and f == 0 and j == 0):
				_window(foot + turn * Vector3(0.0, 0.0, r * 0.98), turn, wide - PIER * 0.7)
	if door:
		entrance(Vector3(0.0, 0.0, (radius_at.call(0.5 / floors) as float) + PIER * 0.45))
	return floors * STOREY


## The front door of a tall building at `at`: ice pillars, a double door, and
## a snowy canopy with two lanterns.
func entrance(at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		door(at + Vector3(side * 0.27, 0.0, 0.06), 0.5, 1.85)
		for c: int in 4:
			block(Vector3(0.3, 0.52, 0.42), at + Vector3(side * 0.78, (c + 0.5) * 0.52, 0.12))
		beam(at + Vector3(side * 0.85, 1.7, 0.3), at + Vector3(side * 0.85, 2.12, 0.78), 0.07, 0.07)
		lamps.append(at + Vector3(side * 0.78, 1.62, 0.42))
	wood(Vector3(2.1, 0.1, 0.95), at + Vector3(0.0, 2.2, 0.42))
	wood(Vector3(2.14, 0.2, 0.07), at + Vector3(0.0, 2.18, 0.9))
	snow_on(Vector3(2.05, 0.2, 0.9), at + Vector3(0.0, 2.33, 0.42))
	hang_icicles(at + Vector3(-1.0, 2.08, 0.92), at + Vector3(1.0, 2.08, 0.92), 0.13, 0.26)


## A flat roof over a square storey: a slab and a low wall of blocks with gaps.
func roof(at: Vector3, half: Vector2) -> void:
	block(Vector3(half.x * 2.0 + 0.4, 0.2, half.y * 2.0 + 0.4), at + Vector3.UP * 0.1)
	snow_on(Vector3(half.x * 2.0 - 0.2, 0.3, half.y * 2.0 - 0.2), at + Vector3.UP * 0.26)
	for side: int in 4:
		var turn: Basis = Basis(Vector3.UP, side * PI * 0.5)
		var along: float = (half.x if side % 2 == 0 else half.y) * 2.0
		var out: float = half.y if side % 2 == 0 else half.x
		var n: int = maxi(2, roundi(along / 0.95))
		for j: int in n:
			block(Vector3(0.5, 0.42, 0.36), at + turn * Vector3(-along * 0.5 + along * j / n, 0.4, out), turn)
			snow_on(Vector3(0.52, 0.1, 0.38), at + turn * Vector3(-along * 0.5 + along * j / n, 0.63, out), turn)


## A crystal of ice: blocks that get narrower, each turned a bit further, up
## to a point `height` above `at`.
func crystal(at: Vector3, width: float, height: float, steps: int) -> void:
	for i: int in steps:
		var wide: float = width * (1.0 - float(i) / steps)
		block(Vector3(wide, height / steps * 1.02, wide), at + Vector3.UP * height * (i + 0.5) / steps,
				Basis(Vector3.UP, i * PI * 0.25))


## A solid wall from `from` to `to` (on the ground), one long block a course.
func wall(from: Vector3, to: Vector3, height: float, thick: float, course: float = 0.6) -> void:
	var along: Vector3 = to - from
	var turn: Basis = Basis(Vector3.UP, atan2(-along.z, along.x))
	for c: int in maxi(1, roundi(height / course)):
		block(Vector3(along.length() * 1.02, course, thick), (from + to) * 0.5 + Vector3.UP * (c + 0.5) * course, turn)


# Three blocks on top of each other, as high as the storey up to the band;
# the middle one is a little wider, like the corner stones of old houses.
func _pier(foot: Vector3, turn: Basis) -> void:
	var high: float = (STOREY - BAND) / 3.0
	for c: int in 3:
		var wide: float = PIER + (0.1 if c % 2 == 1 else 0.0)
		block(Vector3(wide, high, wide), foot + Vector3.UP * (c + 0.5) * high, turn)


# The sill and the pane of one window, set back a little between its piers.
func _window(foot: Vector3, turn: Basis, wide: float) -> void:
	block(Vector3(wide, SILL, PIER * 0.8), foot + Vector3.UP * SILL * 0.5, turn)
	if foot.y < STOREY * ICY_FLOORS:
		wood(Vector3(wide, 0.07, 0.2), foot + Vector3.UP * (SILL + 0.03) + turn * Vector3(0.0, 0.0, 0.17), turn)
		snow_on(Vector3(wide * 0.96, 0.08, 0.18), foot + Vector3.UP * (SILL + 0.09) + turn * Vector3(0.0, 0.0, 0.17), turn)
	var high: float = STOREY - SILL - BAND
	panes.append(Transform3D(turn.scaled_local(Vector3(wide, high, 0.08)),
			foot + Vector3.UP * (SILL + high * 0.5) + turn * Vector3(0.0, 0.0, 0.06)))
