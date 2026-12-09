extends TestCase
## Expeditions (features/expedition/): after the giant final find is claimed
## a new expedition starts at a new site with a different giant find; the
## collection, Bearville and money carry over; new pits bury missing kinds
## first; it is all saved. Also the walk-in museum's layout.

var level: Node3D = null
var expedition: ExpeditionService = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	await wait_frames(2)
	expedition = GameSession.expedition


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_next_expedition_needs_the_giant_find() -> void:
	check_eq(expedition.number, 1, "the first expedition")
	var first_final: SpecimenDefinition = GameSession.pit.final_find
	check(first_final != null and first_final.id == expedition.final_id, "the expedition picked this pit's giant find")
	expedition.request_next_expedition()
	await wait_frames(4)
	check_eq(expedition.number, 1, "refused before the giant find is claimed")
	GameSession.economy.host_add_money(5000, &"test")
	GameSession.collection.host_collect(&"bone")
	var money: int = GameSession.economy.get_money()
	GameSession.pit.request_claim_final()
	check(GameSession.pit.final_claimed, "claimed")
	var site_before: ExpeditionSite = expedition.site()
	expedition.request_next_expedition()
	await wait_frames(4)
	await wait_for_loading_screen(level)
	check_eq(expedition.number, 2, "expedition 2")
	check(expedition.site() != site_before, "at a new site")
	check(GameSession.pit.final_find != null and GameSession.pit.final_find.id != first_final.id,
			"a different giant find")
	check(not GameSession.pit.final_claimed, "not claimed yet")
	check(GameSession.collection.has_found(&"bone") and GameSession.collection.has_found(first_final.id),
			"the museum carries over")
	check(GameSession.economy.get_money() >= money, "money carries over")
	check_eq(expedition.history.size(), 1, "the first expedition is in the history")
	check(not GameSession.pit.wanted.has("bone"), "the new pit doesn't count the bone as missing")


func test_expedition_is_saved() -> void:
	GameSession.pit.request_claim_final()
	expedition.host_force_next()
	await wait_frames(4)
	await wait_for_loading_screen(level)
	var final: StringName = GameSession.pit.final_find.id
	var wanted: int = GameSession.pit.wanted.size()
	SaveService.save_now()
	expedition.load_snapshot({})
	check_eq(expedition.number, 1, "forgotten")
	check(SaveService.load_into_session(), "save loads")
	check_eq(expedition.number, 2, "expedition 2 comes back")
	check_eq(GameSession.pit.final_find.id, final, "with the same giant find")
	check_eq(GameSession.pit.wanted.size(), wanted, "and the same missing kinds")


func test_museum_has_every_kind_of_stand() -> void:
	var museum: Museum = level.get_node("Museum") as Museum
	var layout: MuseumLayout = museum.layout()
	var all: int = GameSession.collection.all_definitions().size()
	check_eq(layout.exhibits.size(), all, "a stand for every find")
	check(layout.count(MuseumLayout.Kind.TABLE) > 0, "small finds on tables")
	check(layout.count(MuseumLayout.Kind.PODIUM) > 0, "medium finds on podiums")
	check(layout.count(MuseumLayout.Kind.LARGE) > 0, "large finds on large stands")
	check_eq(layout.count(MuseumLayout.Kind.GIANT), GameSession.pit.config.final_finds.size(), "giants in their hall")
	# No two stands overlap.
	for i: int in layout.exhibits.size():
		for j: int in i:
			var a: Vector3 = layout.exhibits[i]["position"]
			var b: Vector3 = layout.exhibits[j]["position"]
			check(Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) > 0.4, "stands %d and %d apart" % [i, j])
	# The museum stands outside the pit rim.
	var config: PitConfig = GameSession.pit.config
	var front: Vector3 = (GameSession.ice.block as PitTerrain).to_local(museum.global_position)
	check(PitOutline.distance(config, front.x, front.z) > 0.0, "the museum's door is outside the rim")


func test_museum_layout_holds_150_finds() -> void:
	var defs: Array[SpecimenDefinition] = []
	var base: Array[SpecimenDefinition] = GameSession.collection.all_definitions()
	for i: int in 155:
		var def: SpecimenDefinition = base[i % base.size()].duplicate() as SpecimenDefinition
		def.id = StringName("standin_%d" % i)
		def.is_final = i < 5
		defs.append(def)
	var museum: Museum = level.get_node("Museum") as Museum
	var layout: MuseumLayout = MuseumLayout.new(museum.config, defs)
	check_eq(layout.exhibits.size(), 155, "155 stands")
	check(layout.total_length() < 120.0, "the building stays under 120 m long (%.0f m)" % layout.total_length())


func test_labels() -> void:
	var def: SpecimenDefinition = GameSession.collection.all_definitions()[0]
	check(MuseumExhibit.label_text(def, {}).contains("Not found"), "unknown finds say so")
	var text: String = MuseumExhibit.label_text(def, {"times": 2, "best_condition": 88.0,
		"first_found": 1796774400, "expedition": 2})
	check(text.contains("Expedition 2") and text.contains("88 %") and text.contains("Fine") and text.contains("x2"),
			"name, date, expedition, quality: %s" % text)
	check_eq(MuseumExhibit.quality_word(100.0), "Pristine", "pristine")
