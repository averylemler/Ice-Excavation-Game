extends TestCase
## The dug map (PitDugMap): dug ice under the surface shows up for the ice
## shader; find hollows and hidden caves don't (Avery: see your own digging,
## but no spoilers). Builds pit 4242.

var level: Node3D = null
var terrain: PitTerrain = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	terrain = GameSession.ice.block as PitTerrain
	await wait_for_loading_screen(level)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_fresh_pit_shows_no_hollows_or_caves() -> void:
	terrain.dug_map.rebuild_now()
	Log.info(&"debug", " | ".join(terrain.dug_map.debug_lines()))
	check_eq(terrain.dug_map.dug_columns(), 0, "nothing dug in a fresh pit (find hollows and caves hidden)")


func test_a_tunnel_under_the_surface_is_in_the_map() -> void:
	var sy: float = terrain.surface_y()
	var c: Vector2 = terrain.config.camp_center + Vector2(8.0, 5.0)
	var seed: int = 1
	for i: int in 10:
		GameSession.ice.host_carve_exact(CarveOp.create(Vector3(c.x + i * 0.3, sy - 0.9, c.y), 0.35, 0.3, seed))
		seed += 1
	await wait_frames(2)
	terrain.dug_map.rebuild_now()
	var run: Vector2 = terrain.dug_map.column_at(c.x + 1.5, c.y)
	check(run.x > 0.3 and run.x < 0.9, "tunnel top about 0.55 m down (%.2f)" % run.x)
	check(run.y > run.x and run.y < 1.6, "tunnel bottom below its top (%.2f)" % run.y)
	check_eq(terrain.dug_map.column_at(c.x + 1.5, c.y + 3.0), Vector2(-1.0, -1.0), "untouched ice beside it")
	# Live updates (no rebuild_now): a new pocket shows within a moment.
	GameSession.ice.host_carve_exact(CarveOp.create(Vector3(c.x, sy - 2.0, c.y + 2.0), 0.5, 0.3, seed))
	await tree.create_timer(0.5).timeout
	var pocket: Vector2 = terrain.dug_map.column_at(c.x, c.y + 2.0)
	check(pocket.x > 1.3 and pocket.x < 2.1, "pocket 2 m down shows (%.2f)" % pocket.x)


func test_a_tunnel_inside_a_mound_is_in_the_map() -> void:
	# BUGS B-026: dug space above the flat surface (inside a mound) was left out.
	var sy: float = terrain.surface_y()
	var mound: AABB = GameSession.pit.mounds[0]
	var c: Vector3 = mound.get_center()
	check(PitMounds.height_at(c.x + 0.3, c.z, mound) > 0.9, "the mound is tall enough for the test")
	var seed: int = 1
	for i: int in 8:
		GameSession.ice.host_carve_exact(CarveOp.create(Vector3(c.x - 0.4 + i * 0.2, sy + 0.4, c.z), 0.25, 0.3, seed))
		seed += 1
	await wait_frames(2)
	terrain.dug_map.rebuild_now()
	var run: Vector2 = terrain.dug_map.column_at(c.x + 0.3, c.z)
	check(run.x < -0.3 and run.x > -0.9, "tunnel top about 0.6 m above the flat surface (%.2f)" % run.x)
	check(run.y > run.x and run.y < 0.1, "tunnel bottom below its top, above the surface (%.2f)" % run.y)
