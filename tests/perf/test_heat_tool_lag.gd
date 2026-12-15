extends TestCase
## The hair dryer stuttered while melting around a find (BUGS B-022): every
## melt remeshed all chunks its search box touched (about 8.5), 8 times a
## second. Now only chunks whose points really changed are remeshed, and
## finished chunks that miss a busy frame are swapped in on the next one.

const SEED: int = 1373197632  # Avery's pit from the bug report

var level: Node3D = null
var terrain: PitTerrain = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	terrain = GameSession.ice.block as PitTerrain
	terrain.rebuild_all_now()
	GameSession.upgrades.host_unlock(&"tool_hair_dryer")
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_melting_around_a_find_remeshes_few_chunks() -> void:
	# Avery melted around an arctic fox; since each kind is buried at most
	# once per pit (B-021) this seed may have none, so use the shallowest
	# find buried under the surface (not in a mound) then.
	var fox: Specimen = null
	var shallowest: Specimen = null
	for find: Specimen in GameSession.specimen.finds:
		if find.definition.id == &"arctic_fox" and (fox == null or find.position.y > fox.position.y):
			fox = find
		if find.bounds().end.y < terrain.surface_y() - 0.5 and (shallowest == null or find.position.y > shallowest.position.y):
			shallowest = find
	if fox == null:
		fox = shallowest
	check(fox != null, "the pit has a buried find")
	if fox == null:
		return
	var box: AABB = fox.bounds()
	var mid: Vector3 = box.get_center()
	var seed: int = 1
	var y: float = terrain.surface_y()
	while y > box.end.y + 0.15:  # a shaft down to just above the fox
		for dx: float in [-0.4, 0.0, 0.4]:
			for dz: float in [-0.4, 0.0, 0.4]:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(mid.x + dx, y, mid.z + dz), 0.4, 0.0, seed, 0.0, 0.0))
				seed += 1
		y -= 0.3
	terrain.rebuild_all_now()
	var rebuilt: Array[int] = [0]
	var count: Callable = func(_coord: Vector3i) -> void: rebuilt[0] += 1
	terrain.chunk_rebuilt.connect(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var melts: int = 40
	for i: int in melts:
		GameSession.ice._last_swing_msec.clear()
		var x: float = mid.x + rng.randf_range(-box.size.x * 0.6, box.size.x * 0.6)
		var z: float = mid.z + rng.randf_range(-box.size.z * 0.6, box.size.z * 0.6)
		var hit: Vector3 = Vector3(x, terrain.floor_height(x, z, terrain.surface_y()) + 0.02, z)
		GameSession.ice.request_carve(terrain.to_global(hit), Vector3.DOWN, &"hair_dryer")
		await tree.create_timer(ToolCatalog.get_tool(&"hair_dryer").swing_cooldown).timeout  # its real pace
	var t_stop: int = Time.get_ticks_msec()
	while terrain.pending_rebuilds() > 0 and Time.get_ticks_msec() - t_stop < 3000:
		await tree.process_frame
	terrain.chunk_rebuilt.disconnect(count)
	var per_melt: float = float(rebuilt[0]) / melts
	Log.info(&"debug", "hair dryer around the find: %.1f chunk rebuilds per melt (was about 8.5)" % per_melt)
	check(per_melt < 5.0, "%.1f chunk rebuilds per melt (limit 5)" % per_melt)
	check(terrain.pending_rebuilds() == 0, "every melted chunk was swapped in")


func test_a_melt_that_changes_nothing_remeshes_nothing() -> void:
	var p: Vector3 = Vector3(21.0, terrain.surface_y() + 1.0, 23.0)  # in the air above the ice
	var result: IceCarveResult = terrain.carve(CarveOp.create(p, 0.11, 0.0, 5, 0.0, 0.0))
	check(result.max_point.x < result.min_point.x, "no points changed")
	check_eq(terrain.pending_rebuilds(), 0, "nothing queued for meshing")
