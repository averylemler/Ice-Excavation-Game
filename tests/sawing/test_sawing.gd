extends TestCase
## Saw lines and ice blocks (Avery 2026-12-19): saws cut grooves along a
## drawn line, a closed shape pops out as a block and goes into the pack
## when it fits (Avery 2026-12-20), blocks bigger than a pack must be sawn
## into pieces, and blocks left on the floor are saved.
## See DECISIONS "Saws cut drawn lines; ice blocks".

const SEED: int = 4242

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


func test_groove_shape() -> void:
	var slot: SawSlot = SawSlot.create(Vector3.ZERO, Vector3(1, 0, 0), Vector3.DOWN, -0.1, 0.35, 0.045)
	check(slot.distance(Vector3(0.5, -0.2, 0.0)) < 0.0, "inside the groove")
	check_near(slot.distance(Vector3(0.5, -0.2, 0.1)), 0.055, 0.001, "beside the groove")
	check(slot.distance(Vector3(0.5, -0.5, 0.0)) > 0.0, "below the bottom of the cut")
	var wobbly: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3(0.3, 0.005, 0), Vector3(0.6, 0, 0.004),
		Vector3(1.0, 0, 0)])
	check_eq(SawLine.simplify(wobbly, 0.02).size(), 2, "a nearly straight line is one groove")


func test_one_line_cuts_a_groove_and_frees_nothing() -> void:
	var at: Vector3 = _clear_spot()
	var out: Dictionary = GameSession.saws.host_saw_exact(PackedVector3Array([at + Vector3(-0.3, 0, 0), at + Vector3(0.3, 0, 0)]),
			Vector3.DOWN, &"hand_saw")
	check(terrain.sample(at + Vector3.DOWN * 0.2) > 0.0, "the groove is open 20 cm down")
	check(terrain.sample(at + Vector3(0, -0.2, 0.12)) < 0.0, "but only a few cm wide")
	check(terrain.sample(at + Vector3.DOWN * 0.45) < 0.0, "and only as deep as the saw")
	check_eq(GameSession.blocks.blocks.size(), 0, "a single line frees no block")
	check((out["cut"] as float) > 1.0, "the groove took ice out")
	check_near(GameSession.inventory.get_litres(1), 0.0, 0.001, "as sawdust, not into the pack")


func test_a_closed_square_pops_out_a_block() -> void:
	var at: Vector3 = _clear_spot()
	var out: Dictionary = GameSession.saws.host_saw_exact(SawCheats.square(at, 0.5), Vector3.DOWN, &"hand_saw")
	check_eq((out["new"] as Array).size(), 1, "one block came free")
	var litres: float = (out["new"] as Array)[0] if not (out["new"] as Array).is_empty() else 0.0
	check(litres > 35.0 and litres < 75.0, "about 0.4 x 0.4 x 0.33 m of ice (%.1f L)" % litres)
	check(terrain.sample(at + Vector3.DOWN * 0.15) > 0.0, "the pit has a hole where the block was")
	check_eq(GameSession.blocks.blocks.size(), 0, "the block went straight into the pack (Avery 2026-12-20)")
	check_near(GameSession.inventory.get_litres(1), litres, 0.01, "all of it")


func test_a_block_bigger_than_the_pack_stays() -> void:
	var at: Vector3 = _clear_spot()
	GameSession.saws.host_saw_exact(SawCheats.square(at, 0.8), Vector3.DOWN, &"hand_saw")
	check_eq(GameSession.blocks.blocks.size(), 1, "the block is bigger than the 60 L pack and stays")
	if GameSession.blocks.blocks.is_empty():
		return
	var block: IceBlock = GameSession.blocks.blocks.values()[0]
	check(not GameSession.blocks.fits_a_pack(block.litres), "it can't fit any pack (%.0f L)" % block.litres)
	GameSession.blocks.request_pick_up(block.id)
	check_eq(GameSession.blocks.blocks.size(), 1, "picking it up is refused")
	check_near(GameSession.inventory.get_litres(1), 0.0, 0.001, "nothing went in the pack")


func test_saw_a_big_block_into_pieces_and_carry_them() -> void:
	var at: Vector3 = _clear_spot()
	GameSession.inventory.host_add_ice(1, GameSession.inventory.get_capacity())  # full: the pieces stay out
	GameSession.saws.host_saw_exact(SawCheats.square(at, 0.5), Vector3.DOWN, &"hand_saw")
	var big: IceBlock = GameSession.blocks.blocks.values()[0] if not GameSession.blocks.blocks.is_empty() else null
	check(big != null, "a block to cut")
	if big == null:
		return
	var total: float = big.litres
	var console: CheatConsole = CheatConsole.new()
	SawCheats.register(console, GameSession.saws, func() -> PlayerController: return null)
	console.execute("saw_split %d" % big.id)
	check_eq(GameSession.blocks.blocks.size(), 2, "one cut across it makes two blocks")
	for id: int in GameSession.blocks.blocks.keys():
		var half: IceBlock = GameSession.blocks.get_block(id)
		var box: AABB = half.bounds()
		var line: PackedVector3Array = PackedVector3Array([Vector3(box.get_center().x, box.end.y, box.position.z),
			Vector3(box.get_center().x, box.end.y, box.end.z)])
		GameSession.saws.host_saw_exact(line, Vector3.DOWN, &"chainsaw", id)
	check_eq(GameSession.blocks.blocks.size(), 4, "four quarters (the full pack leaves them on the floor)")
	GameSession.inventory.host_remove_ice(1, 99999.0)
	var pieces: float = 0.0
	var worth: float = 0.0
	for block: IceBlock in GameSession.blocks.blocks.values():
		check(GameSession.blocks.can_carry(block.litres, 1), "a quarter fits in the empty pack (%.1f L)" % block.litres)
		check(terrain.sample(block.bounds().get_center() + Vector3.DOWN * (block.bounds().size.y * 0.5)) < 0.0
				or block.bounds().position.y < at.y - 0.2, "each piece rests on the ice")
		pieces += block.litres
		worth += block.litres * block.value_per_litre
	check(pieces < total and pieces > total * 0.6, "the grooves took a little of the block")
	var ids: Array[int] = GameSession.blocks.blocks.keys()
	GameSession.blocks.request_pick_up(ids[0])
	check_eq(GameSession.blocks.blocks.size(), 3, "one picked up, three left")
	for id: int in ids:
		GameSession.blocks.request_pick_up(id)
	check_eq(GameSession.blocks.blocks.size(), 0, "all four were picked up")
	check_near(GameSession.inventory.get_litres(1), pieces, 0.01, "their ice is in the pack")
	check_near(GameSession.inventory.get_value(1), worth * GameSession.blocks.config.block_value_multiplier, 0.05,
			"sawn blocks are worth more")


func test_blocks_are_saved() -> void:
	var at: Vector3 = _clear_spot()
	GameSession.inventory.host_add_ice(1, GameSession.inventory.get_capacity())  # full: the block stays out
	GameSession.saws.host_saw_exact(SawCheats.square(at, 0.5), Vector3.DOWN, &"hand_saw")
	var data: Dictionary = GameSession.blocks.get_snapshot()
	var litres: float = (GameSession.blocks.blocks.values()[0] as IceBlock).litres if not GameSession.blocks.blocks.is_empty() else 0.0
	GameSession.blocks.reset_for_new_pit()
	check_eq(GameSession.blocks.blocks.size(), 0, "cleared")
	GameSession.blocks.load_snapshot(data)
	check_eq(GameSession.blocks.blocks.size(), 1, "the block came back")
	if not GameSession.blocks.blocks.is_empty():
		check_near((GameSession.blocks.blocks.values()[0] as IceBlock).litres, litres, 0.001, "same size")
	await wait_frames(1)
	check_eq(level.find_children("IceBlock_*", "IceBlockView", true, false).size(), 1, "and it is drawn")


func test_saw_hurts_a_find_it_cuts_through() -> void:
	var specimens: SpecimenService = GameSession.specimen
	var index: int = -1
	for i: int in specimens.finds.size():
		if specimens.finds[i].position.y < terrain.surface_y() - 4.0:
			index = i
			break
	check(index >= 0, "a buried find")
	if index < 0:
		return
	var p: Vector3 = specimens.finds[index].position + Vector3.UP * 0.15
	GameSession.saws.host_saw_exact(PackedVector3Array([p + Vector3(-0.4, 0, 0), p + Vector3(0.4, 0, 0)]),
			Vector3.DOWN, &"chainsaw")
	check(specimens.condition_of(index) < 100.0, "the chainsaw's groove damaged it")


# A flat spot on the surface near camp, away from finds, mounds and posts.
func _clear_spot() -> Vector3:
	var config: PitConfig = GameSession.pit.config
	var top: float = terrain.surface_y()
	for r: float in [5.0, 6.0, 7.0, 8.0, 9.0]:
		for step: int in 16:
			var angle: float = TAU * step / 16.0
			var xz: Vector2 = config.camp_center + Vector2(cos(angle), sin(angle)) * r
			var p: Vector3 = Vector3(xz.x, top, xz.y)
			var ok: bool = absf(terrain.floor_height(xz.x, xz.y, top + 2.0) - top) < 0.07
			for box: AABB in terrain.volume.rules.soft_boxes + terrain.volume.rules.mounds:
				if box.grow(2.0).has_point(Vector3(p.x, box.get_center().y, p.z)):
					ok = false
			if ok:
				return p
	check(false, "found a clear spot")
	return Vector3(config.camp_center.x + 6.0, top, config.camp_center.y)
