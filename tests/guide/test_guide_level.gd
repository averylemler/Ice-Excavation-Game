extends TestCase
## The guide in the real level: goals follow what the player does, the bear
## leads the first dig and goes home, hints show once, and the cards never
## cover another card (Avery's temperature warning) and can be turned off.
## Uses the Small pit.

var level: Node3D = null
var site: PitSiteGuide = null
var player: PlayerController = null
var _old_path: String = ""


func before_each() -> void:
	_old_path = GameSettings.path
	GameSettings.path = "user://test_guide_settings.cfg"
	var settings: GameSettings = GameSettings.current()
	settings.forget_hints()
	settings.set_next_goal(true)
	settings.set_first_hints(true)
	settings.set_control_tips(true)
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	PitLaunch.new_pit_size = 0
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_for_loading_screen(level)
	await wait_frames(3)
	site = level.get_node("GuideSite") as PitSiteGuide
	player = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)
	GameSettings.current().forget_hints()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_guide_settings.cfg"))
	GameSettings.path = _old_path


func _goal() -> String:
	site.guide.refresh()
	return site.guide.goal.resource_path.get_file().get_basename() if site.guide.goal != null else ""


func test_goals_follow_the_first_dig() -> void:
	var me: int = Net.local_peer_id()
	check_eq(_goal(), "01_meet", "a new game starts with the bear")
	check(site.goal_card.shown().contains("polar bear"), "the card shows it: %s" % site.goal_card.shown())
	check(site.spot(&"mound").is_finite(), "a place to dig, also in a pit without mounds")
	await wait_frames(2)
	check(site.marker.visible, "an arrow over it")
	player.teleport_to(site.spot(&"mound") + Vector3.UP * 0.3)
	check_eq(_goal(), "02_chip", "at the mound: chip")
	GameSession.inventory.host_add_ice(me, 10.0)
	check_eq(_goal(), "03_fill", "some ice: fill the pack")
	GameSession.inventory.host_add_ice(me, 1000.0)
	check_eq(_goal(), "04_sell", "a full pack: sell it")
	GameSession.economy.request_sell()
	check_eq(_goal(), "05_spoon", "sold: the Spoon")
	check_eq(site.guide.spot(), &"mound", "not enough money: keep digging")
	GameSession.economy.host_add_money(20, &"test")
	site.guide.refresh()
	check(site.guide.ready_now and site.guide.spot() == &"shop", "enough money: to the shop")
	GameSession.upgrades.request_buy(&"tool_spoon")
	check_eq(_goal(), "06_first_find", "then the first find")
	GameSession.collection.host_collect(&"bone")
	check_eq(_goal(), "07_chisel", "then the Chisel")
	check(site.guide.bear_says() == "", "the bear is done leading")


func test_the_night_goal_comes_first() -> void:
	GameSession.day_night.request_set_time(GameSession.day_night.config.day_seconds - 60.0)
	check_eq(_goal(), "08_night", "dusk without a jacket: the tent")
	check(site.guide.ready_now, "late enough to sleep")
	GameSession.upgrades.host_unlock(&"insulated_jacket")
	check(_goal() != "08_night", "not with a jacket")


func test_the_bear_leads_and_goes_home() -> void:
	var view: VillageView = (level.get_node("Village") as VillageSite).view
	check(site.bear.bear == view.bear, "the bear from the stand leads")
	check(view.bear.global_position.distance_to(player.global_position) < 5.0, "it greets the player at camp")
	check(view.lend_bear() == null, "it can't be lent twice")
	var mound: Vector3 = site.spot(&"mound")
	var deadline: int = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		player.teleport_to(view.bear.global_position + Vector3.UP * 0.3)  # keep up with it
		await tree.process_frame
		if view.bear.global_position.distance_to(mound) < 3.0 and view.bear.pose != PolarBear.Pose.WALK:
			break
	check(view.bear.global_position.distance_to(mound) < 3.0, "it walked to the mound (%s from %s)" % [
			view.bear.global_position, mound])
	GameSettings.current().set_next_goal(false)
	await wait_frames(3)
	check(site.bear.bear == null and view.bear.global_position.is_equal_approx(view.bear_home()), "guide off: back at its stand")
	check(not site.goal_card.visible and not site.marker.visible, "guide off: no card, no arrow")


func test_the_way_goes_around_mounds() -> void:
	GameSession.pit.host_start_pit(4242, 1)  # Small pits rarely have a mound
	await wait_frames(3)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var none: Array[Vector3] = []
	var mounds: Array[AABB] = GameSession.pit.mounds
	var c: Vector3 = terrain.to_global(mounds[0].get_center())
	var side: Vector3 = Vector3(c.x, 0.0, c.z).normalized().cross(Vector3.UP) * 5.0
	var from: Vector3 = Vector3(c.x, 0.0, c.z) - side
	var to: Vector3 = Vector3(c.x, 0.0, c.z) + side
	var path: PackedVector3Array = GuidePath.find(from, to, terrain, mounds, none, PitSiteGuide.CONFIG)
	check(path.size() > 2, "not straight through the mound")
	check(path[path.size() - 1].is_equal_approx(to), "it gets there")
	for i: int in path.size() - 1:
		for k: int in 10:
			var p: Vector3 = terrain.to_local(path[i].lerp(path[i + 1], k / 10.0))
			check(PitMounds.height_at(p.x, p.z, mounds[0]) < 0.7, "never over the top of the mound")


func test_hints_show_once_and_wait_their_turn() -> void:
	await wait_frames(5)
	check(site.hints.current == null, "nothing but the bear talks before the first dig (the welcome letter waits)")
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 10.0)
	site.hints.trigger(&"dusk")
	await wait_frames(3)
	check_eq(site.hints.current.id, &"dusk", "danger first")
	check(site.hint_card.shown().contains("sun is going down"), "the card shows it")
	site.hints.clear()
	site.hints.trigger(&"dusk")
	await wait_frames(3)
	check(site.hints.current == null, "seen hints don't come back")
	GameSettings.current().load_file()
	check(GameSettings.current().has_seen_hint(&"dusk") and not GameSettings.current().has_seen_hint(&"scanner"), "remembered on disk")
	GameSettings.current().set_first_hints(false)
	site.hints.trigger(&"deeper")
	await wait_frames(3)
	check(site.hints.current == null, "hints off: none")


func test_cards_cover_nothing() -> void:
	var hazards: PitSiteHazards = level.get_node("Hazards") as PitSiteHazards
	site.triggers.set_process(false)  # the cold would bring its own hint
	hazards.cold.set_warmth(20.0)
	var old_size: Vector2i = tree.root.size
	tree.root.size = Vector2i(1600, 900)
	var screen: Rect2 = tree.root.get_visible_rect()
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 1000.0)
	for hint: GuideHint in site.hints.hints:
		site.hints.show_now(hint.id)
		await wait_frames(2)
		var cards: Array[Control] = [site.goal_card, site.hint_card, hazards.warmth_card()]
		for name: String in ["StatsCard", "ContextHints", "ToolBar"]:
			cards.append(level.find_children("*", name, true, false)[0] as Control)
		for i: int in cards.size():
			check(cards[i].is_visible_in_tree(), "%s shows with %s" % [cards[i].name, hint.id])
			check(screen.encloses(cards[i].get_global_rect()), "%s is on screen with %s" % [cards[i].name, hint.id])
			for k: int in i:
				check(not cards[i].get_global_rect().intersects(cards[k].get_global_rect()),
						"%s and %s don't overlap (%s)" % [cards[i].name, cards[k].name, hint.id])
	await _check_freed_banner()
	tree.root.size = old_size


# The "FREED!" banner stays between the goal and the hint.
func _check_freed_banner() -> void:
	var richest: SpecimenDefinition = null
	for def: SpecimenDefinition in GameSession.collection.all_definitions():
		if richest == null or def.display_name.length() > richest.display_name.length():
			richest = def
	GameSession.specimen.specimen_freed.emit(richest, 100.0, 1234567)
	await wait_frames(2)
	for node: Node in level.get_node("%Hud").find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label.text.contains("FREED!"):
			check(label.is_visible_in_tree(), "the banner shows")
			for card: Control in [site.goal_card, site.hint_card]:
				check(not label.get_global_rect().intersects(card.get_global_rect()), "%s is clear of the banner %s %s" % [
						card.name, label.get_global_rect(), card.get_global_rect()])
