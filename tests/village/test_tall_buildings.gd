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
		for block: Transform3D in VillageTall.blocks(kind):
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
	var windows: MultiMesh = (building.get_node("Windows") as MultiMeshInstance3D).multimesh
	building.set_progress(0.0)
	check_eq(windows.visible_instance_count, 0, "nothing built: no windows")
	building.set_progress(0.5)
	check(windows.visible_instance_count > 0 and windows.visible_instance_count < windows.instance_count, "half built: some windows")
	building.set_progress(1.0)
	check_eq(windows.visible_instance_count, windows.instance_count, "finished: all of them")
	building.show_time(1.0, 21.5)
	var glass: ShaderMaterial = (building.get_node("Windows") as MultiMeshInstance3D).material_override as ShaderMaterial
	check_eq(glass.get_shader_parameter(&"night"), 1.0, "lit at night")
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
