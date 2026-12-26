extends TestCase
## The museum's ice hall (Avery: arched windows, high ceilings, a chandelier
## in the middle, all made of ice): you can walk in at the door and through to
## the giant finds hall, nothing hangs in the way, props of museum upgrades
## fit under the vault, the light follows the time of day, and the hall still
## builds for 150 finds.

var level: Node3D = null
var museum: Museum = null


func before_each() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	await wait_frames(2)
	museum = level.get_node("Museum") as Museum


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# What a player-sized capsule sweeping from a to b (museum space) runs into.
func _way_blocked(a: Vector3, b: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.8
	query.shape = body
	query.collision_mask = PhysicsLayers.WORLD
	query.transform = Transform3D(Basis.IDENTITY, museum.to_global(a + Vector3.UP))
	query.motion = museum.to_global(b) - museum.to_global(a)
	var free: PackedFloat32Array = museum.get_world_3d().direct_space_state.cast_motion(query)
	return free[0] < 0.999


func test_you_can_walk_in_and_through_to_the_giants() -> void:
	await wait_frames(3)
	var hall: MuseumLayout = museum.layout()
	check(not _way_blocked(Vector3(0.0, 0.0, 3.0), Vector3(0.0, 0.0, -3.0)), "in through the front door")
	check(not _way_blocked(Vector3(0.0, 0.0, -3.0), Vector3(0.0, 0.0, -hall.main_length - 0.9)), "down the middle and under the arch")
	check(_way_blocked(Vector3(6.0, 0.0, -2.0), Vector3(6.0, 0.0, 2.0)), "the front wall is solid")
	var side: float = hall.hall_width * 0.5
	check(_way_blocked(Vector3(side - 1.2, 0.0, -3.0), Vector3(side + 2.0, 0.0, -3.0)), "so are the walls under the windows")


func test_the_chandelier_hangs_high_in_the_middle() -> void:
	var lamp: Node3D = museum.find_child("Chandelier", true, false) as Node3D
	check(lamp != null, "there is a chandelier")
	var at: Vector3 = museum.to_local(lamp.global_position)
	check_near(at.x, 0.0, 0.01, "in the middle across")
	check_near(at.z, -museum.layout().main_length * 0.5, 0.01, "in the middle along")
	var crystals: MeshInstance3D = lamp.get_node("Crystals") as MeshInstance3D
	var lowest: float = at.y + crystals.get_aabb().position.y
	check(lowest > museum.config.large_size.y + museum.config.large_fit + 1.0, "clear of the largest finds (%.1f m)" % lowest)


func test_upgrade_props_fit_under_the_vaults() -> void:
	var main: HallShell.Hall = MuseumBuilding.main_hall(museum.config, museum.layout())
	var giant: HallShell.Hall = MuseumBuilding.giant_hall(museum.config, museum.layout())
	for look: UpgradeLook in (level.get_node("UpgradeLooks") as UpgradeLooks).config.looks:
		var hall: HallShell.Hall = giant if look.anchor == &"museum_giant" else main
		if look.prop == &"spotlights" or look.prop == &"skylight":
			var gap: float = hall.vault_y(look.offset.x) - look.offset.y
			check(gap > -hall.thickness * 0.5 and gap < 0.7, "%s hangs from the vault (gap %.2f m)" % [look.prop, gap])


func test_the_light_follows_the_day() -> void:
	var clock: DayNightService = GameSession.day_night
	clock.request_set_speed(0.0)
	var lamp: OmniLight3D = museum.find_child("Chandelier", true, false).find_children("*", "OmniLight3D", true, false)[0] as OmniLight3D
	var light: MuseumLight = museum.get_node("MuseumLight") as MuseumLight
	clock.request_set_time(clock.config.day_seconds * 0.5)
	light.refresh()
	var by_day: float = lamp.light_energy
	check_near(clock.darkness(), 0.0, 0.01, "it is day")
	clock.request_set_time(clock.config.day_seconds + clock.config.night_seconds * 0.5)
	light.refresh()
	check(clock.darkness() > 0.9, "it is night")
	check(lamp.light_energy > by_day * 1.5, "the chandelier shines brighter at night")
	check_near(museum.config.pane_material.get_shader_parameter(&"daylight") as float, 1.0 - clock.darkness(), 0.01, "windows know it is night")


func test_labels_stay_on_their_plaques() -> void:
	for def: SpecimenDefinition in GameSession.collection.all_definitions():
		GameSession.collection.host_collect(def.id, 88.0)
	for def: SpecimenDefinition in GameSession.collection.all_definitions():
		var exhibit: MuseumExhibit = museum.exhibit_for(def.id)
		if exhibit.kind == MuseumLayout.Kind.TABLE:
			continue
		var room: float = museum.config.podium_size.x - 0.22
		match exhibit.kind:
			MuseumLayout.Kind.LARGE: room = MuseumStands.LARGE_PLAQUE.x
			MuseumLayout.Kind.GIANT: room = MuseumStands.GIANT_PLAQUE.x
		for label: Label3D in exhibit.find_children("*", "Label3D", false, false):
			if label.text.contains("Quality"):
				check(UiStyle.text_size_3d(label).x <= room, "%s fits its plaque" % def.display_name)


func test_the_hall_builds_for_150_finds() -> void:
	var defs: Array[SpecimenDefinition] = []
	var base: Array[SpecimenDefinition] = GameSession.collection.all_definitions()
	for i: int in 155:
		var def: SpecimenDefinition = base[i % base.size()].duplicate() as SpecimenDefinition
		def.is_final = i < 5
		defs.append(def)
	var big: MuseumLayout = MuseumLayout.new(museum.config, defs)
	var root: Node3D = Node3D.new()
	level.add_child(root)
	var from: int = Time.get_ticks_msec()
	var lamps: Dictionary[OmniLight3D, float] = MuseumBuilding.build(root, museum.config, big, MuseumStands.new(museum.config), 6.0)
	var took: int = Time.get_ticks_msec() - from
	check(took < 2000, "built in %d ms" % took)
	check(lamps.size() <= 32, "a sane number of lamps (%d)" % lamps.size())
	var hall: HallShell.Hall = MuseumBuilding.main_hall(museum.config, big)
	check(hall.bay_length() > hall.window_half * 2.0 + 0.8, "windows keep apart")
