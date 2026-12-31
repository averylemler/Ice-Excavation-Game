extends TestCase
## Visible upgrades (Avery, 2026-12-20): owning an upgrade puts its props in
## the world, also for upgrades that come from a save made before looks
## existed; Glass Display Cases put every stand under glass; the museum's
## ticket upgrades pay at sunrise. See DECISIONS "Building and Decor ...".

var level: Node3D = null


func before_each() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _looks() -> UpgradeLooks:
	return level.get_node("UpgradeLooks") as UpgradeLooks


func test_every_look_names_a_real_upgrade_prop_and_anchor() -> void:
	var anchors: PackedStringArray = ["museum", "museum_hall", "museum_giant", "museum_centre", "bearville", "bear_stand", "camp"]
	for look: UpgradeLook in _looks().config.looks:
		check(GameSession.upgrades.get_definition(look.upgrade) != null, "%s is an upgrade" % look.upgrade)
		check(anchors.has(String(look.anchor)), "%s has a known anchor (%s)" % [look.upgrade, look.anchor])
		var prop: Node3D = PropKit.build(look.prop)
		check(prop.get_child_count() > 0, "prop %s has a model" % look.prop)
		prop.free()


func test_buying_shows_the_look_and_a_loaded_save_shows_it_too() -> void:
	check_eq(_looks().shown_count(), 0, "nothing owned, nothing shown")
	GameSession.upgrades.host_unlock(&"fish_market")
	check_eq(_looks().shown_count(), 1, "the fish market stall appears in Bearville")
	var owned: Dictionary = {"owned": PackedStringArray(["owls_appraisal", "ice_broker_1", "honey_bakery"])}
	GameSession.upgrades.load_snapshot(owned)  # like an old save with upgrades bought before looks existed
	check_eq(_looks().shown_count(), 3, "every owned upgrade's look shows after loading, the fish market's is gone")


func test_glass_display_cases_put_finds_under_glass() -> void:
	var museum: Museum = level.get_node("Museum") as Museum
	var any: MuseumExhibit = null
	for def: SpecimenDefinition in GameSession.collection.all_definitions():
		if not def.is_final:
			any = museum.exhibit_for(def.id)
			break
	check(any != null and not any.has_glass(), "no glass to start")
	GameSession.upgrades.host_unlock(&"display_cases")
	check(any.has_glass(), "Glass Display Cases: the stand is under glass")


func test_ticket_booth_pays_at_sunrise() -> void:
	var tickets: MuseumTickets = level.get_node("MuseumTickets") as MuseumTickets
	var defs: Array[SpecimenDefinition] = GameSession.collection.all_definitions()
	for i: int in 4:
		GameSession.collection.host_collect(defs[i].id, 80.0)
	check_eq(tickets.todays_takings(), 0, "no tickets without the Ticket Booth")
	GameSession.upgrades.host_unlock(&"ticket_booth")
	check_eq(tickets.todays_takings(), 100, "$25 for each of the 4 kinds on show")
	var before: int = GameSession.economy.get_money()
	tickets._apply_pay()
	check_eq(GameSession.economy.get_money() - before, 100, "paid at sunrise")
