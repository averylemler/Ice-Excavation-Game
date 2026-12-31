extends TestCase
## Bearville's tall buildings: deeper ice builds higher, blocks and windows
## match, the bear walks round the buildings and not through them, and the
## skyline fits every pit size.

const CONFIG: String = "res://data/village/village_config.tres"
const PIT: String = "res://data/pit/pit_config.tres"


func test_deeper_ice_builds_higher() -> void:
	var config: VillageConfig = load(CONFIG)
	var before: float = 0.0
	for grade: int in config.buildings_per_layer.size():
		var top: float = 0.0
		for i: int in range(config.buildings_per_layer[grade - 1] if grade > 0 else 0, config.buildings_per_layer[grade]):
			top = maxf(top, VillageBuildings.height(config.plan[i]))
		check(top > before, "ice layer %d builds up to %.1f m, the one above %.1f m" % [grade, top, before])
		before = top
	check(before > 40.0, "the deepest ice builds a real skyscraper")


func test_shapes_match_their_numbers() -> void:
	for kind: StringName in VillageTall.KINDS:
		check(kind in VillageBuildings.KINDS, "%s is a building" % kind)
		var reach: float = 0.0
		var top: float = 0.0
		var last: float = -1.0
		for block: Transform3D in VillageBuildings.blocks(kind):
			check(block.origin.y >= last, "%s: blocks are listed bottom to top" % kind)
			last = block.origin.y
			for corner: int in 8:
				var p: Vector3 = block * AABB(Vector3.ONE * -0.5, Vector3.ONE).get_endpoint(corner)
				reach = maxf(reach, Vector2(p.x, p.z).length())
				top = maxf(top, p.y)
		check(absf(top - VillageTall.HEIGHT[kind]) < 0.5, "%s is %.1f m high (HEIGHT %.1f)" % [kind, top, VillageTall.HEIGHT[kind]])
		check(absf(reach - VillageTall.FOOTPRINT[kind]) < 0.5, "%s reaches %.1f m (FOOTPRINT %.1f)" % [kind, reach, VillageTall.FOOTPRINT[kind]])


func test_windows_go_in_with_the_walls() -> void:
	var building: VillageBuilding = VillageBuilding.new()
	tree.root.add_child(building)
	building.setup(&"skyscraper", 6, Color.WHITE, 0.0)
	var windows: MultiMesh = building.layer("Windows").close_up.multimesh
	building.set_progress(0.0)
	check_eq(windows.visible_instance_count, 0, "nothing built: no windows")
	building.set_progress(0.5)
	check(windows.visible_instance_count > 0 and windows.visible_instance_count < windows.instance_count, "half built: some windows")
	building.set_progress(1.0)
	check_eq(windows.visible_instance_count, windows.instance_count, "finished: all of them")
	building.show_time(1.0, 21.5)
	var glass: ShaderMaterial = building.layer("Windows").close_up.material_override as ShaderMaterial
	check_eq(glass.get_shader_parameter(&"night"), 1.0, "lit at night")
	building.queue_free()


func test_every_building_has_doors_snow_and_details() -> void:
	for kind: StringName in VillageBuildings.KINDS:
		var parts: VillageParts = VillageBuildings.parts(kind)
		check(not parts.blocks.is_empty() and not parts.snow.is_empty(), "%s: ice and snow" % kind)
		if kind in [&"fire_pit", &"town_square"]:
			continue
		check(not parts.timber.is_empty(), "%s: timber" % kind)
		if kind != &"stadium":
			check(not parts.panes.is_empty() and not parts.lamps.is_empty(), "%s: windows and a lantern by the door" % kind)
		check_eq(VillageBuildings.parts(kind).blocks, parts.blocks, "%s: the same on every PC" % kind)
		for list: Array[Transform3D] in [parts.blocks, parts.timber, parts.snow]:
			var climbs: bool = true
			for i: int in range(1, list.size()):
				climbs = climbs and list[i].origin.y >= list[i - 1].origin.y
			check(climbs, "%s: listed bottom to top" % kind)


func test_details_go_up_with_the_walls() -> void:
	var building: VillageBuilding = VillageBuilding.new()
	tree.root.add_child(building)
	building.setup(&"lodge", 1, Color.WHITE, 0.0)
	building.set_progress(0.0)
	var timber: MultiMesh = building.layer("Timber").close_up.multimesh
	check_eq(building.blocks_shown() + timber.visible_instance_count, 0, "nothing there yet")
	building.set_progress(0.5)
	check(timber.visible_instance_count > 0 and timber.visible_instance_count < timber.instance_count, "half up: some timber")
	check(not (building.get_node("Extras") as Node3D).visible, "no lanterns yet")
	building.set_progress(1.0)
	for called: String in ["Timber", "Snow", "Icicles", "Windows"]:
		var multi: MultiMesh = building.layer(called).close_up.multimesh
		check_eq(multi.visible_instance_count, multi.instance_count, "finished: all of " + called)
	check((building.get_node("Extras") as Node3D).visible, "lanterns up")
	building.queue_free()


func test_town_fits_every_pit_and_the_bear_walks_round_buildings() -> void:
	var config: VillageConfig = load(CONFIG)
	var pit: PitConfig = (load(PIT) as PitConfig).duplicate() as PitConfig
	for size: int in pit.sizes.size():
		pit.use_size(size)
		var layout: VillageLayout = VillageLayout.new(config, pit)
		var stand: Vector3 = layout.stand()
		for i: int in config.plan.size():
			var plot: Vector3 = layout.plot(i)
			var mine: float = VillageBuildings.footprint(config.plan[i])
			check(plot.distance_to(stand) > mine + 4.0, "size %d: %s clear of the bear's stand" % [size, config.plan[i]])
			for j: int in i:
				if config.plan[i] == &"town_square" or config.plan[j] in [&"fire_pit", &"town_square"]:
					continue
				var gap: float = plot.distance_to(layout.plot(j)) - mine - VillageBuildings.footprint(config.plan[j])
				check(gap > 0.3, "size %d: %s %d and %s %d are %.1f m apart" % [size, config.plan[i], i, config.plan[j], j, gap])
			var path: PackedVector3Array = layout.path_to_plot(i)
			for k: int in range(1, path.size()):
				for j: int in config.plan.size():
					if config.plan[j] in [&"fire_pit", &"town_square"]:
						continue
					var near: Vector3 = Geometry3D.get_closest_point_to_segment(layout.plot(j), path[k - 1], path[k])
					var room: float = near.distance_to(layout.plot(j)) - VillageBuildings.footprint(config.plan[j])
					check(room > 0.2, "size %d: on the way to %s %d the bear is %.1f m from %s %d" % [size, config.plan[i], i, room, config.plan[j], j])


func test_stadium_bears_have_the_realistic_body() -> void:
	var building: VillageBuilding = VillageBuilding.new()
	building.setup(&"stadium", 6, Color.WHITE, 0.0)
	tree.root.add_child(building)
	var fans: int = 0
	for node: Node in building.find_children("*", "MultiMeshInstance3D", true, false):
		var crowd: MultiMesh = (node as MultiMeshInstance3D).multimesh
		var look: ShaderMaterial = crowd.mesh.surface_get_material(0) as ShaderMaterial if crowd.mesh is ArrayMesh else null
		if look != null and look.shader == BearSkin.SKIN_SHADER:
			fans += crowd.instance_count
			var tall: float = crowd.mesh.get_aabb().end.y
			check(tall > 1.5 and tall < 2.3, "a waving fan is %.2f m tall" % tall)
	check(fans == VillageFittings.FANS.size(), "%d fans on the stands" % fans)
	await tree.process_frame
	var players: Array[Node] = building.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is PolarBear)
	check(players.size() == 2, "%d hockey players" % players.size())
	for node: Node in players:
		var paw: Vector3 = (node as PolarBear).paw()
		check(paw.y > 0.4 and paw.y < 1.4 and paw.z > 0.2, "a player holds the stick in front of it, at %s" % paw)
	building.queue_free()
