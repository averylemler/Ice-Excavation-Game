extends TestCase
## The museum's ice halls (Avery: arched windows, high ceilings, a chandelier
## in the middle, all made of ice; "curves around the edge of the pit"): they
## follow the rim of every size of pit without touching it, you can walk in at
## the door and round to the giant finds hall, nothing hangs in the way, the
## ice takes the colour of each expedition's site, props of museum upgrades
## fit under the vault, the light follows the time of day, and the hall still
## builds for 150 finds.

## Of the 125 planned finds: how many go on tables and on podiums.
const SMALL: int = 57
const MEDIUM: int = 37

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


# A spot in the bent halls: `along` metres from the front door toward the
# giants, `x` metres off the middle line (below 0 = the pit side).
func _in_hall(along: float, x: float = 0.0) -> Vector3:
	return museum.bend().bent(Vector3(x, 0.0, -museum.layout().main_length * 0.5 - along))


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


func test_you_can_walk_in_and_round_to_the_giants() -> void:
	await wait_frames(3)
	var hall: MuseumLayout = museum.layout()
	var half: float = hall.main_length * 0.5
	check(not _way_blocked(Vector3(0.0, 0.0, 3.0), Vector3(0.0, 0.0, -3.0)), "in through the front door")
	check(not _way_blocked(Vector3(0.0, 0.0, -3.0), _in_hall(0.0)), "through the archway to under the chandelier")
	var aisle: float = 0.0 if hall.large_lanes % 2 == 0 else 2.45  # past the large stands
	for wing: float in [-1.0, 1.0]:
		var at: float = 0.0
		while at < half - 2.0:
			check(not _way_blocked(_in_hall(wing * at, aisle), _in_hall(wing * (at + 1.0), aisle)), "down wing %d at %.0f m" % [wing, at])
			at += 1.0
	check(not _way_blocked(_in_hall(half - 1.0), _in_hall(half + 3.0)), "under the arch to the giants")
	var past: float = 3.0
	while past < hall.centre_front - 2.5:  # step by step: the hall curves
		check(not _way_blocked(_in_hall(half + past), _in_hall(half + past + 1.0)), "and on between them at %.0f m" % past)
		past += 1.0
	check(_way_blocked(Vector3(4.0, 0.0, -2.8), Vector3(4.0, 0.0, 2.0)), "the front wall is solid")
	var side: float = hall.hall_width * 0.5
	check(_way_blocked(_in_hall(0.0, side - 1.2), _in_hall(0.0, side + 2.0)), "so are the walls under the windows")
	var end: Transform3D = MuseumBuilding.near_end(museum.bend())
	check(_way_blocked(end * Vector3(0.0, 0.0, 1.5 - side), end * Vector3(0.0, 0.0, -side - 2.0)), "and the round end")


func test_the_halls_follow_the_rim_of_every_pit() -> void:
	_check_plan(GameSession.collection.all_definitions())


# Avery: 25 finds in each of five environments, plus the giants. Sizes like
# the planned finds: half small, a third medium, the rest large.
func test_there_is_room_for_125_finds_and_the_giants() -> void:
	var defs: Array[SpecimenDefinition] = []
	for i: int in 130:
		var def: SpecimenDefinition = SpecimenDefinition.new()
		def.id = StringName("planned_%d" % i)
		def.is_final = i >= 125
		def.block_size = Vector3.ONE * (0.7 if i < SMALL else (1.8 if i < SMALL + MEDIUM else 3.2))
		defs.append(def)
	var plan: MuseumLayout = MuseumLayout.new(museum.config, defs)
	check_eq(plan.exhibits.size(), 130, "a stand for every find")
	check(plan.hall_width < 32.0 and plan.main_length <= museum.config.max_hall_length + 1.0,
			"still a hall, not a hangar (%.0f x %.0f m)" % [plan.main_length, plan.hall_width])
	_check_plan(defs)


# Avery: the giant finds are life-size and fit in the museum. The planned
# five (width, height, length): tugboat, spinosaurus, locomotive, jade dragon
# and the tree of the green lost city.
func test_giants_are_shown_at_real_size() -> void:
	var defs: Array[SpecimenDefinition] = []
	for def: SpecimenDefinition in GameSession.collection.all_definitions():
		if not def.is_final:
			defs.append(def)
	for size: Vector3 in [Vector3(4.5, 8.0, 15.0), Vector3(2.5, 5.6, 14.0), Vector3(2.9, 3.9, 12.0),
			Vector3(3.0, 4.8, 12.0), Vector3(5.0, 8.0, 7.0)]:
		var def: SpecimenDefinition = SpecimenDefinition.new()
		def.id = StringName("giant_%.1f_%.0f" % [size.x, size.z])
		def.is_final = true
		def.block_size = size
		check(GiantRows.shown(museum.config, def).is_equal_approx(size), "%s at real size" % def.id)
		defs.append(def)
	var plan: MuseumLayout = MuseumLayout.new(museum.config, defs, MuseumSite.new(museum.config, GameSession.pit.config).tightest)
	MuseumSite.new(museum.config, GameSession.pit.config).bend(plan)
	check(plan.giant_length < 40.0, "still a hall, not a hangar (%.1f m)" % plan.giant_length)
	var hall: HallShell.Hall = MuseumBuilding.giant_hall(museum.config, plan)
	for entry: Dictionary in plan.exhibits:
		if entry["kind"] == MuseumLayout.Kind.GIANT:
			var shown: Vector3 = GiantRows.shown(museum.config, entry["definition"] as SpecimenDefinition)
			var at: Vector3 = entry["position"]
			var out: float = absf(at.x) + minf(shown.x, shown.z) * 0.5
			check(at.y + shown.y < hall.vault_y(out) - 0.5, "%s stands clear of the vault" % (entry["definition"] as SpecimenDefinition).id)
	_check_plan(defs)
	var ship: SpecimenDefinition = SpecimenDefinition.new()
	ship.block_size = Vector3(102.0, 36.0, 17.0)
	check_near(GiantRows.shown(museum.config, ship).x, museum.config.giant_fit, 0.01, "what can't fit is shown small")


# Lays `defs` out for every size of pit: the halls stay beside the rim, off
# Bearville's ground, and no two stands touch.
func _check_plan(defs: Array[SpecimenDefinition]) -> void:
	var pit: PitConfig = GameSession.pit.config
	var size_now: int = pit.size_index
	for size: int in pit.sizes.size():
		pit.use_size(size)
		var site: MuseumSite = MuseumSite.new(museum.config, pit)
		var plan: MuseumLayout = MuseumLayout.new(museum.config, defs, site.tightest)
		var bend: HallBend = site.bend(plan)
		var nearest: float = INF
		var farthest: float = 0.0
		for i: int in 60:
			var z: float = -(plan.total_length()) * i / 59.0
			var wide: float = plan.hall_width if -z < plan.main_length else plan.giant_width
			var gap: float = site.rim_gap_at(bend.bent(Vector3(-wide * 0.5 - museum.config.wall_thickness, 0.0, z)))
			nearest = minf(nearest, gap)
			farthest = maxf(farthest, gap)
		check(nearest >= museum.config.wall_past_rim - 0.3, "size %d: the halls keep off the rim (%.1f m)" % [size, nearest])
		check(farthest < 16.0, "size %d: and stay beside it (%.1f m)" % [size, farthest])
		var turn: float = rad_to_deg(bend.frame(0.0).basis.z.angle_to(bend.frame(-plan.total_length()).basis.z))
		check(turn > 60.0, "size %d: they curve (%.0f degrees)" % [size, turn])
		var town: VillageLayout = VillageLayout.new(GameSession.village.config, pit)
		var square: Vector2 = Vector2(town.centre().x, town.centre().z)
		var ends: Array[Vector3] = [MuseumBuilding.near_end(bend) * Vector3(0.0, 0.0, -plan.hall_width * 0.5),
			bend.frame(-plan.total_length()) * Vector3(0.0, 0.0, -plan.giant_width * 0.5)]
		for end: Vector3 in ends:
			var far: float = site.from_camp(end).distance_to(square)
			check(far > 30.0, "size %d: Bearville keeps its ground (%.0f m from the square)" % [size, far])
		_check_town(size, site, plan, bend, town)
		var spots: Array[Dictionary] = []
		for entry: Dictionary in plan.exhibits:
			var kind: int = entry["kind"]
			var r: float = 0.1
			match kind:
				MuseumLayout.Kind.PODIUM: r = 0.45
				MuseumLayout.Kind.LARGE: r = 1.75
				MuseumLayout.Kind.GIANT:
					_check_giant(size, bend, plan, entry)
					continue
			spots.append({"at": bend.bent(entry["position"] as Vector3), "r": r})
		for table: Dictionary in plan.tables:
			for end: float in [-1.0, 0.0, 1.0]:
				var at: Transform3D = bend.stand(table["position"] as Vector3)
				spots.append({"at": at * Vector3(0.0, 0.0, end * 1.25), "r": 0.0, "table": table})
		for i: int in spots.size():
			for j: int in i:
				if spots[i].get("table") == spots[j].get("table") and spots[i].has("table"):
					continue
				if (spots[i]["r"] as float) + (spots[j]["r"] as float) < 0.15 and spots[i].has("table") != spots[j].has("table"):
					continue  # a find on its table
				var gap: Vector3 = (spots[i]["at"] as Vector3) - (spots[j]["at"] as Vector3)
				var far: float = Vector2(gap.x, gap.z).length() - (spots[i]["r"] as float) - (spots[j]["r"] as float)
				check(far > 0.15, "size %d: stands %d and %d keep apart (%.2f m)" % [size, i, j, far])
		for entry: Dictionary in plan.exhibits:
			for other: Dictionary in plan.exhibits:
				if entry["kind"] == MuseumLayout.Kind.GIANT and other["kind"] == MuseumLayout.Kind.GIANT and entry != other:
					var near: float = INF
					var theirs: PackedVector2Array = _outline(bend, other)
					for p: Vector2 in _outline(bend, entry):
						for q: Vector2 in theirs:
							near = minf(near, p.distance_to(q))
					check(near > 1.2, "size %d: room to walk between %s and %s (%.2f m)" % [size,
							(entry["definition"] as SpecimenDefinition).id, (other["definition"] as SpecimenDefinition).id, near])
	pit.use_size(size_now)


# Points round the edge of a giant's stand, seen from above (museum space).
func _outline(bend: HallBend, entry: Dictionary) -> PackedVector2Array:
	var at: Transform3D = bend.stand(entry["position"] as Vector3, entry["facing"] as float)
	var size: Vector3 = entry["size"]
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in 13:
		var t: float = i / 12.0 - 0.5
		for s: float in [-0.5, 0.5]:
			for p: Vector3 in [at * Vector3(t * size.x, 0.0, s * size.z), at * Vector3(s * size.x, 0.0, t * size.z)]:
				out.append(Vector2(p.x, p.z))
	return out


# A giant's stand keeps a way to walk between it and the walls.
func _check_giant(size: int, bend: HallBend, plan: MuseumLayout, entry: Dictionary) -> void:
	var half: float = plan.giant_width * 0.5
	var end: Transform3D = bend.frame(-plan.total_length())
	var walls: PackedVector2Array = PackedVector2Array()
	for i: int in 121:
		var round_it: Vector3 = end * Vector3(cos(PI * i / 120.0) * half, 0.0, -sin(PI * i / 120.0) * half)
		walls.append(Vector2(round_it.x, round_it.z))
		for side: float in [-half, half]:
			var p: Vector3 = bend.bent(Vector3(side, 0.0, -plan.main_length - plan.giant_length * i / 120.0))
			walls.append(Vector2(p.x, p.z))
	var near: float = INF
	for p: Vector2 in _outline(bend, entry):
		for q: Vector2 in walls:
			near = minf(near, p.distance_to(q))
	check(near > 1.2, "size %d: room to walk behind %s (%.2f m)" % [size, (entry["definition"] as SpecimenDefinition).id, near])


func test_the_ice_takes_the_colour_of_each_site() -> void:
	var seen: Array[Color] = []
	var names: PackedStringArray = PackedStringArray()
	for i: int in 5:
		var wall: Color = museum.config.ice_material.get_shader_parameter(&"wall_color")
		check(not seen.has(wall), "expedition %d has its own colour" % (i + 1))
		seen.append(wall)
		names.append(museum.config.tint_for(i + 1).display_name)
		check(museum.config.sign_material.albedo_color.is_equal_approx(museum.config.tint_for(i + 1).sign_board), "signs too")
		GameSession.expedition.load_snapshot({"number": i + 2})  # announces the next site without a new pit
	check_eq(", ".join(names), "Blue, Green, Amber, Red, Pink", "in Avery's order")
	check((museum.config.ice_material.get_shader_parameter(&"wall_color") as Color).is_equal_approx(seen[0]), "and then it starts over")


func test_the_chandelier_hangs_high_in_the_middle() -> void:
	var lamp: Node3D = museum.find_child("Chandelier", true, false) as Node3D
	check(lamp != null, "there is a chandelier")
	var at: Vector3 = museum.to_local(lamp.global_position)
	check(Vector2(at.x, at.z).distance_to(Vector2(_in_hall(0.0).x, _in_hall(0.0).z)) < 0.01, "in the middle of the main hall")
	check(absf(at.x) < 0.5, "straight in from the front door (%.2f m off)" % at.x)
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
	var site: MuseumSite = MuseumSite.new(museum.config, GameSession.pit.config)
	var big: MuseumLayout = MuseumLayout.new(museum.config, defs, site.tightest)
	var root: Node3D = Node3D.new()
	level.add_child(root)
	var from: int = Time.get_ticks_msec()
	var lamps: Dictionary[OmniLight3D, float] = MuseumBuilding.build(root, museum.config, big, site.bend(big), MuseumStands.new(museum.config), 6.0)
	var took: int = Time.get_ticks_msec() - from
	check(took < 2000, "built in %d ms" % took)
	check(lamps.size() <= 40, "a sane number of lamps (%d)" % lamps.size())
	var hall: HallShell.Hall = MuseumBuilding.main_hall(museum.config, big)
	check(hall.bay_length() > hall.window_half * 2.0 + 0.8, "windows keep apart")


# No building of the finished town (tall ones and the stadium too) reaches the halls.
func _check_town(size: int, site: MuseumSite, plan: MuseumLayout, bend: HallBend, town: VillageLayout) -> void:
	var kinds: Array[StringName] = GameSession.village.config.plan
	for i: int in kinds.size():
		var plot: Vector2 = Vector2(town.plot(i).x, town.plot(i).z)
		var room: float = INF
		for k: int in 121:
			var z: float = -plan.total_length() * k / 120.0
			var half: float = (plan.hall_width if -z < plan.main_length else plan.giant_width) * 0.5 + museum.config.wall_thickness
			for side: float in [-1.0, 0.0, 1.0]:
				room = minf(room, site.from_camp(bend.bent(Vector3(side * half, 0.0, z))).distance_to(plot))
		room -= VillageBuildings.footprint(kinds[i])
		check(room > 2.0, "size %d: %s %d is %.1f m from the museum" % [size, kinds[i], i, room])
