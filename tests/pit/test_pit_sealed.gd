extends TestCase
## Sealed pockets in the ice are not drawn while the camera is in the open air
## (PitAirMap, BUGS B-028): a find's hollow nobody has dug to is hidden, it
## shows once a shaft reaches it, a fresh chip is drawn at once, and from
## inside the ice everything is drawn.

const SEED: int = 777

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


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# Above the middle of the pit, in the sky.
func _sky() -> Vector3:
	var c: Vector2 = terrain.config.camp_center
	return Vector3(c.x, terrain.surface_y() + 2.0, c.y)


# Chunks around the find's middle that have a node (its hollow's ice).
func _hollow_chunks(find: Specimen) -> Array[Vector3i]:
	var step: float = terrain.volume.cell_size * terrain.volume.chunk_cells
	var out: Array[Vector3i] = []
	var box: AABB = find.bounds()
	for key: Vector3i in terrain.meshed_chunks():
		if AABB(Vector3(key) * step, Vector3.ONE * step).intersects(box):
			out.append(key)
	return out


# A find well inside the ice: 2 m under the surface and 2 m above the air
# gap under the ice (that gap is open air, it leads to the chamber).
func _deep_find() -> Specimen:
	var best: Specimen = null
	for find: Specimen in GameSession.specimen.finds:
		var box: AABB = find.bounds()
		if box.end.y < terrain.surface_y() - 2.0 and box.position.y > terrain.config.floor_y() + 2.0 \
				and (best == null or find.position.y < best.position.y):
			best = find
	return best


func _drawn_count(keys: Array[Vector3i]) -> int:
	var n: int = 0
	for key: Vector3i in keys:
		if terrain.air_map.is_drawn(key):
			n += 1
	return n


func test_a_buried_hollow_is_hidden_from_the_sky() -> void:
	terrain.air_map.update_now(_sky())
	var find: Specimen = _deep_find()
	check(find != null, "the pit has a deep find")
	if find == null:
		return
	var keys: Array[Vector3i] = _hollow_chunks(find)
	check(not keys.is_empty(), "the find's hollow is meshed")
	check_eq(_drawn_count(keys), 0, "no chunk of the sealed hollow is drawn")
	var top: Vector3i = Vector3i((_sky() - Vector3(0.0, 2.2, 0.0)) / (terrain.volume.cell_size * terrain.volume.chunk_cells))
	check(terrain.air_map.is_drawn(top), "the surface by camp is drawn")


func test_digging_to_a_hollow_shows_it() -> void:
	var find: Specimen = _deep_find()
	if find == null:
		check(false, "the pit has a deep find")
		return
	var mid: Vector3 = find.bounds().get_center()
	var y: float = terrain.surface_y() + 0.1
	var seed: int = 1
	while y > mid.y:  # a shaft from the surface into the hollow
		GameSession.ice.host_carve_exact(CarveOp.create(Vector3(mid.x, y, mid.z), 0.4, 0.0, seed, 0.0, 0.0))
		seed += 1
		y -= 0.3
	terrain.rebuild_all_now()
	terrain.air_map.update_now(_sky())
	var keys: Array[Vector3i] = _hollow_chunks(find)
	check_eq(_drawn_count(keys), keys.size(), "every chunk of the opened hollow is drawn")


func test_a_fresh_chip_is_drawn_before_the_next_pass() -> void:
	terrain.air_map.update_now(_sky())
	var find: Specimen = _deep_find()
	if find == null:
		check(false, "the pit has a deep find")
		return
	var keys: Array[Vector3i] = _hollow_chunks(find)
	var mid: Vector3 = find.bounds().get_center()
	GameSession.ice.host_carve_exact(CarveOp.create(mid, 0.3, 0.0, 9, 0.0, 0.0))
	var step: float = terrain.volume.cell_size * terrain.volume.chunk_cells
	check(terrain.air_map.is_drawn(Vector3i((mid / step).floor())), "the chipped chunk is drawn right away")
	check(_drawn_count(keys) < keys.size() or keys.size() <= 1, "the rest of the sealed hollow stays hidden")


func test_from_inside_the_ice_everything_is_drawn() -> void:
	var find: Specimen = _deep_find()
	if find == null:
		check(false, "the pit has a deep find")
		return
	terrain.air_map.update_now(find.bounds().get_center() + Vector3(0.0, find.bounds().size.y, 0.0) + Vector3.UP * 0.5)
	var keys: Array[Vector3i] = _hollow_chunks(find)
	check_eq(_drawn_count(keys), keys.size(), "camera in solid ice: all drawn")


func test_the_cheat_turns_it_off() -> void:
	terrain.air_map.update_now(_sky())
	var console: CheatConsole = level.get_node("%CheatConsole") as CheatConsole
	console.execute("pit_sealed off")
	var all: Array[Vector3i] = terrain.meshed_chunks()
	check_eq(_drawn_count(all), all.size(), "off: every chunk drawn")
	console.execute("pit_sealed on")
	check(_drawn_count(all) < all.size(), "on: sealed chunks hidden again")
