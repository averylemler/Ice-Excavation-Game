extends TestCase
## Hidden caves with chests, cave-ins with support beams, and the deep cold.
## One level per test (each builds pit 4242).

var level: Node3D = null
var player: PlayerController = null
var hazards: PitSiteHazards = null
var console: CheatConsole = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	player = level.find_children("*", "PlayerController", true, false)[0] as PlayerController
	hazards = level.get_node("Hazards") as PitSiteHazards
	console = level.get_node("%CheatConsole") as CheatConsole
	await wait_for_loading_screen(level)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_caves_are_placed_from_the_seed_away_from_finds() -> void:
	var caves: CaveService = GameSession.caves
	var pit: PitService = GameSession.pit
	check(caves.caves.size() >= pit.config.layers.size() - caves.config.first_layer, "a cave in every deep layer (%d)" % caves.caves.size())
	var again: Array[Dictionary] = CaveLayout.place(caves.config, pit.config, pit.seed, [])
	check(again.size() >= caves.caves.size(), "placing again works")
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	for cave: Dictionary in caves.caves:
		var box: AABB = cave["box"]
		var layer: int = cave["layer"]
		check(layer >= caves.config.first_layer, "no caves in the top layer")
		for entry: Dictionary in pit.layout:
			var find_box: AABB = entry["box"]
			check(not box.intersects(find_box), "cave clear of %s" % (entry["definition"] as SpecimenDefinition).id)
		var room: Vector4 = (cave["rooms"] as Array)[0]
		check(terrain.sample(Vector3(room.x, room.y, room.z)) > 0.0, "the cave is hollow")
		check(terrain.sample(box.get_center() + Vector3.UP * (box.size.y * 0.5 + 0.5)) < 0.0, "with ice above it")
	check_eq(hazards.cave_view.chests().size(), caves.caves.size(), "a chest in every cave")


func test_chest_gives_hidden_upgrades_then_money_and_is_saved() -> void:
	var caves: CaveService = GameSession.caves
	var up: UpgradeService = GameSession.upgrades
	var hidden: Array[UpgradeDefinition] = up.get_hidden_definitions()
	check(hidden.size() >= 5, "hidden upgrades exist (%d)" % hidden.size())
	for def: UpgradeDefinition in up.get_all_definitions():
		check(not def.hidden, "%s is not in the shop" % def.id)
	console.execute("cave_goto 0")
	hazards.cave_view.chests()[0].interact()
	check(caves.is_open(0), "chest 0 open")
	var first: StringName = caves.opened[0][0]
	check(up.is_owned(first), "its hidden upgrade is owned (%s)" % first)
	check(not hazards.cave_view.chests()[0].is_closed(), "the chest shows open")
	for def: UpgradeDefinition in hidden:
		up.host_unlock(def.id)
	var money: int = GameSession.economy.get_money()
	caves.request_open(1)
	check(GameSession.economy.get_money() > money, "money once every hidden upgrade is found")
	caves.request_open(1)
	SaveService.save_now()
	caves.set_caves(caves.caves)
	check(not caves.is_open(0), "cleared")
	check(SaveService.load_into_session(), "save loads")
	check(caves.is_open(0) and caves.is_open(1), "open chests come back from the save")
	check(not hazards.cave_view.chests()[1].is_closed(), "and show open")


func test_cave_in_and_support_beams() -> void:
	var service: CaveInService = GameSession.cave_ins
	var caves: CaveService = GameSession.caves
	var index: int = -1
	for i: int in caves.caves.size():
		if caves.caves[i]["layer"] < 2:
			continue
		console.execute("cave_goto %d" % i)
		await wait_frames(2)
		if service.at_risk(player.global_position):
			index = i
			break
	check(index >= 0, "a deep cave's roof can fall in")
	var feet: Vector3 = player.global_position
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 40.0, 40.0)
	var alert: CaveInAlert = hazards.cave_in_alert()
	check(service.config.warning_seconds >= 10.0, "at least 10 s of warning, time to stand a beam")
	var usual: Vector3 = Vector3(service.config.warning_seconds, service.config.fall_seconds, service.config.buried_seconds)
	service.config.warning_seconds = 0.3
	service.config.fall_seconds = 0.4
	service.config.buried_seconds = 0.2
	console.execute("cave_in")
	await wait_frames(3)
	check(alert.text().contains("Move away"), "the warning says what to do: '%s'" % alert.text())
	check(hazards.cave_in_view.effects()[0].crack_steps() > 0, "cracks show in the ice")
	var death: PlayerDeath = (level.get_node("Survival") as PitSiteSurvival).death
	var fell: Array[PackedInt32Array] = []
	service.falling.connect(func(_spot: Vector3, trapped: PackedInt32Array) -> void: fell.append(trapped))
	while fell.is_empty():
		await tree.process_frame
	check(fell[0].has(Net.local_peer_id()), "the player under it is trapped")
	check(player.pinned and not death.dead, "they watch the ice come down before they die")
	check_eq(alert.text(), "", "the warning is gone once the ice falls")
	while not death.dead and Time.get_ticks_msec() < 600000:
		await tree.process_frame
	service.config.warning_seconds = usual.x
	service.config.fall_seconds = usual.y
	service.config.buried_seconds = usual.z
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	check(terrain.sample(terrain.to_local(feet + Vector3.UP)) < 0.0, "rubble fills the spot")
	check(death.dead, "the caught player died")
	check(death.cause == &"crushed" or death.cause == &"suffocated", "crushed or buried (%s)" % death.cause)
	check(SaveService.saves_held(), "saves are held after dying")
	tree.paused = false
	SaveService.hold_saves(false)  # the rest of the test saves
	check_near(GameSession.inventory.get_litres(Net.local_peer_id()), 20.0, 0.5, "half the pack lost")
	# Support beams
	console.execute("cave_goto %d" % index)
	await wait_frames(2)
	var plans: BlueprintService = GameSession.blueprints
	var foot: Vector3 = player.global_position
	plans.request_place(&"support_beam", foot, foot + Vector3.UP * 2.0, 0.0)
	plans.host_finish_all()
	check(service.beams.is_empty(), "no beams before buying them")
	GameSession.upgrades.host_unlock(&"support_beams")
	check_eq(service.beam_limit(), 6, "six beams")
	var spot: Vector3 = player.global_position
	plans.request_place(&"support_beam", spot, spot + Vector3.UP * 2.0, 0.0)
	check(service.beams.is_empty(), "only a blueprint until it is filled with ice")
	plans.host_finish_all()
	check_eq(service.beams.size(), 1, "a beam stands")
	check(not service.at_risk(spot), "no cave-ins next to it")
	check_eq(hazards.cave_in_view.beam_nodes().size(), 1, "the beam is drawn")
	service.request_remove_beam(0)
	var held: Array[bool] = []
	service.settled.connect(func(_spot: Vector3, braced: bool) -> void: held.append(braced))
	service.host_start_cave_in(Net.local_peer_id(), spot)
	await wait_frames(2)
	check(alert.text().contains("support beam"), "with a beam to spare the warning says to put it up")
	plans.request_place(&"support_beam", spot, spot + Vector3.UP * 2.0, 0.0)
	plans.host_finish_all()
	await wait_frames(2)
	check_eq(held, [true] as Array[bool], "a beam during the warning stops the cave-in at once")
	check(hazards.cave_in_view.effects().is_empty() and alert.text() == "", "cracks and warning end")
	plans.request_place(&"support_beam", Vector3(0.0, 30.0, 0.0), Vector3(0.0, 32.0, 0.0), 0.0)
	plans.host_finish_all()
	check_eq(service.beams.size(), 1, "no beam without a roof")
	SaveService.save_now()
	service.reset_for_new_pit()
	check(SaveService.load_into_session(), "save loads")
	check_eq(service.beams.size(), 1, "beams come back from the save")
	hazards.cave_in_view.beam_nodes()[0].interact()
	check(service.beams.is_empty(), "E takes a beam down")


func test_deep_cold_and_jackets() -> void:
	var cold: ColdMeter = hazards.cold
	check_eq(cold.drain_at(3.0), 0.0, "no cold near the surface")
	var bare: float = cold.drain_at(30.0)
	check(bare > cold.drain_at(12.0), "colder deeper")
	check(cold.config.max_warmth / bare > 60.0 and cold.config.max_warmth / bare < 150.0,
			"about a minute or two at 30 m without a jacket (%.0f s)" % (cold.config.max_warmth / bare))
	GameSession.upgrades.host_unlock(&"insulated_jacket")
	check_near(cold.drain_at(30.0), bare * 0.5, 0.001, "the jacket halves the cold")
	console.execute("cave_goto 3")
	await wait_frames(2)
	var start: float = cold.warmth
	await tree.create_timer(0.5).timeout
	check(cold.warmth < start, "warmth drains deep down")
	cold.set_warmth(5.0)
	check(player.speed_scale < 0.7, "cold makes you slow (%.2f)" % player.speed_scale)
	cold.config.freeze_seconds = 0.1
	cold.set_warmth(0.0)
	await tree.create_timer(0.4).timeout
	cold.config.freeze_seconds = 6.0
	check(player.global_position.y > -1.0, "frozen: back to camp")
	check_near(cold.warmth, cold.config.warmth_after_freeze, 5.0, "warmed up a bit")
