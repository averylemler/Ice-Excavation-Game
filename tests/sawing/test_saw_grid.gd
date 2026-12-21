extends TestCase
## Saw grid cuts (Avery 2026-12-20): an outline, strips inside it, then lines
## across the strips. Every closed cell comes out, no pillars are left, and
## freed blocks go straight into the pack.
## See DECISIONS "Saw grid cuts pop every cell".

const SEED: int = 4242
const SIDE: float = 1.5

var level: Node3D = null
var terrain: PitTerrain = null


func before_each() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	terrain = GameSession.ice.block as PitTerrain
	GameSession.upgrades.host_unlock(&"tool_hand_saw")
	GameSession.upgrades.host_unlock(&"tool_chainsaw")
	GameSession.inventory.host_remove_ice(1, 99999.0)
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_grid_of_hand_drawn_lines_clears_the_square() -> void:
	_big_pack()
	var at: Vector3 = _clear_spot()
	_grid(at, 0.12)
	var left: int = _pit_ice_left(at)
	check(left == 0, "every cell came out (%d spots inside still ice)" % left)
	check_eq(GameSession.blocks.blocks.size(), 0, "no blocks left on the floor")
	var pack: float = GameSession.inventory.get_litres(1)
	# 1.5 x 1.5 m, 0.7 m deep, less the grooves: about 1200 L.
	check(pack > 900.0 and pack < 1600.0, "the cells went into the pack (%.0f L)" % pack)


func test_full_pack_leaves_blocks_on_the_floor() -> void:
	var at: Vector3 = _clear_spot()
	GameSession.inventory.host_add_ice(1, GameSession.inventory.get_capacity())
	GameSession.saws.host_saw_exact(SawCheats.square(at, 0.4), Vector3.DOWN, &"chainsaw")
	check_eq(GameSession.blocks.blocks.size(), 1, "the block stays on the floor")
	if GameSession.blocks.blocks.is_empty():
		return
	var block: IceBlock = GameSession.blocks.blocks.values()[0]
	GameSession.blocks.request_pick_up(block.id)
	check_eq(GameSession.blocks.blocks.size(), 1, "E does nothing while the pack is full")
	_big_pack()
	GameSession.inventory.host_remove_ice(1, 99999.0)
	GameSession.blocks.request_pick_up(block.id)
	check_eq(GameSession.blocks.blocks.size(), 0, "E puts it in the pack once there is room")
	check_near(GameSession.inventory.get_litres(1), block.litres, 0.01, "all of it")


func test_a_scrap_beside_an_older_groove_is_swept_up() -> void:
	_big_pack()
	var at: Vector3 = _clear_spot()
	var h: float = 0.6
	_saw(at + Vector3(-h, 0, 0), at + Vector3(h, 0, 0), 0.0)
	_saw(at + Vector3(-h, 0, 0.15), at + Vector3(h, 0, 0.15), 0.0)  # 15 cm over: a 6 cm scrap between
	var scraps: int = 0
	for ix: int in range(-8, 9):
		var p: Vector3 = at + Vector3(ix * 0.06, -0.3, 0.075)
		scraps += 1 if terrain.sample(p) < 0.0 else 0
	check_eq(scraps, 0, "no scrap of ice is left between the two grooves")
	check(terrain.sample(at + Vector3(0, -0.3, 0.3)) < 0.0, "the ice beyond the grooves is untouched")
	check(GameSession.inventory.get_litres(1) > 0.0, "the scrap went into the pack")


func test_a_line_that_stops_short_still_closes_the_cell() -> void:
	_big_pack()
	var at: Vector3 = _clear_spot()
	_saw(at + Vector3(-0.3, 0, -0.5), at + Vector3(-0.3, 0, 0.5), 0.0)
	_saw(at + Vector3(0.3, 0, -0.5), at + Vector3(0.3, 0, 0.5), 0.0)
	_saw(at + Vector3(-0.3, 0, -0.3), at + Vector3(0.3, 0, -0.3), 0.0)
	check_near(GameSession.inventory.get_litres(1), 0.0, 0.5, "three sides free nothing")
	_saw(at + Vector3(-0.3, 0, 0.3), at + Vector3(0.3, 0, 0.3), 0.12)  # 12 cm shy of both sides
	check(GameSession.inventory.get_litres(1) > 120.0, "the fourth side reached the others and the cell came out (%.0f L)"
			% GameSession.inventory.get_litres(1))
	check(terrain.sample(at + Vector3(0, -0.3, 0)) > 0.0, "the cell's ice is gone from the pit")


# Saws Avery's pattern: an outline, three strips, three lines across them,
# each inner line stopping `short` m before the outline.
func _grid(at: Vector3, short: float) -> void:
	var h: float = SIDE * 0.5
	var c: Array[Vector3] = [at + Vector3(-h, 0, -h), at + Vector3(h, 0, -h), at + Vector3(h, 0, h), at + Vector3(-h, 0, h)]
	for i: int in 4:
		_saw(c[i], c[(i + 1) % 4], 0.0)
	for x: float in [-0.375, 0.0, 0.375]:
		_saw(at + Vector3(x, 0, -h), at + Vector3(x, 0, h), short)
	for z: float in [-0.375, 0.0, 0.375]:
		_saw(at + Vector3(-h, 0, z), at + Vector3(h, 0, z), short)


# Grid spots inside the outline, 30 cm down, that are still pit ice.
func _pit_ice_left(at: Vector3) -> int:
	var left: int = 0
	for ix: int in range(-6, 7):
		for iz: int in range(-6, 7):
			if terrain.sample(at + Vector3(ix * 0.11, -0.3, iz * 0.11)) < 0.0:
				left += 1
	return left


func _big_pack() -> void:
	for i: int in range(1, 7):
		GameSession.upgrades.host_unlock(StringName("bigger_pack_%d" % i))


# Saws a line drawn like a player draws it: points every 4 cm on whatever ice
# surface is under them (so they dip into older grooves), `short` m shy of
# a and b at each end.
func _saw(a: Vector3, b: Vector3, short: float) -> void:
	var dir: Vector3 = (b - a).normalized()
	a += dir * short
	b -= dir * short
	var points: PackedVector3Array = PackedVector3Array()
	var n: int = maxi(2, ceili(a.distance_to(b) / 0.04) + 1)
	for i: int in n:
		var p: Vector3 = a.lerp(b, float(i) / (n - 1))
		var y: float = terrain.floor_height(p.x, p.z, a.y + 0.3)
		points.append(Vector3(p.x, y if y > 0.0 else a.y, p.z))
	GameSession.saws.host_saw_exact(points, Vector3.DOWN, &"chainsaw")


# A flat spot on the surface near camp, away from finds, mounds and posts.
func _clear_spot() -> Vector3:
	var config: PitConfig = GameSession.pit.config
	var top: float = terrain.surface_y()
	for r: float in [6.0, 7.0, 8.0, 9.0, 10.0]:
		for step: int in 16:
			var angle: float = TAU * step / 16.0
			var xz: Vector2 = config.camp_center + Vector2(cos(angle), sin(angle)) * r
			var p: Vector3 = Vector3(xz.x, top, xz.y)
			var ok: bool = absf(terrain.floor_height(xz.x, xz.y, top + 2.0) - top) < 0.07
			for box: AABB in terrain.volume.rules.soft_boxes + terrain.volume.rules.mounds:
				if box.grow(2.5).has_point(Vector3(p.x, box.get_center().y, p.z)):
					ok = false
			if ok:
				return p
	check(false, "found a clear spot")
	return Vector3(config.camp_center.x + 7.0, top, config.camp_center.y)
