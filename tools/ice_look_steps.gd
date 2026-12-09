extends RefCounted
## Steps for tools/ice_look.gd: a stepped dig (shallow to deep), a rough bowl
## like real tool chips leave, and a deep shaft, each seen from a fixed camera.

var tree: SceneTree = null
var _out_dir: String = ""
var _prefix: String = ""


## Digs the holes and saves the shots, then quits.
func run(p_tree: SceneTree, out_dir: String, prefix: String) -> void:
	tree = p_tree
	_out_dir = out_dir
	_prefix = prefix
	SaveService.save_dir = "user://ice_look_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	var ice: IceService = GameSession.ice
	var cfg: PitConfig = terrain.config
	var sy: float = terrain.surface_y()
	# A spot inside the pit, beside the camp, with no mound in the way.
	var base: Vector2 = Vector2.ZERO
	for i: int in 16:
		var a: float = TAU * float(i) / 16.0
		base = cfg.camp_center + Vector2(cos(a), sin(a)) * 12.0 - Vector2(2.7, 2.0)
		var clear: bool = true
		for m: AABB in GameSession.pit.mounds:
			var mc: Vector2 = Vector2(m.get_center().x, m.get_center().z)
			if mc.distance_to(base + Vector2(2.7, 2.0)) < 7.5:
				clear = false
		if clear:
			break
	var seed: int = 900000
	# Stepped dig: four 1.6 m wide holes, 0.4 / 1.0 / 2.0 / 3.5 m deep, side by side.
	var depths: Array[float] = [0.4, 1.0, 2.0, 3.5]
	for i: int in depths.size():
		var cx: float = base.x + float(i) * 1.8
		var y: float = sy
		while y > sy - depths[i]:
			for dx: float in [-0.5, 0.0, 0.5]:
				for dz: float in [-0.5, 0.0, 0.5]:
					ice.host_carve_exact(CarveOp.create(Vector3(cx + dx, y, base.y + dz), 0.35, 0.3, seed))
					seed += 1
			y -= 0.25
	# Rough bowl, like a tool leaves: random chips, deeper in the middle.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var bowl: Vector2 = base + Vector2(2.7, 4.5)
	for i: int in 500:
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * 1.6
		var d: float = (1.0 - r / 1.6) * 1.4 + rng.randf() * 0.15
		var y: float = sy
		while y > sy - d:
			var p: Vector3 = Vector3(bowl.x + cos(a) * r, y, bowl.y + sin(a) * r)
			ice.host_carve_exact(CarveOp.create(p, rng.randf_range(0.12, 0.3), 0.4, seed))
			seed += 1
			y -= 0.2
	# Deep shaft, 2 m wide, 14 m deep.
	var shaft: Vector2 = cfg.camp_center + (base + Vector2(2.7, 2.0) - cfg.camp_center).rotated(0.7)
	var yy: float = sy
	while yy > sy - 14.0:
		for dx: float in [-0.6, 0.0, 0.6]:
			for dz: float in [-0.6, 0.0, 0.6]:
				ice.host_carve_exact(CarveOp.create(Vector3(shaft.x + dx, yy, shaft.y + dz), 0.45, 0.3, seed))
				seed += 1
		yy -= 0.3
	terrain.rebuild_all_now()
	await _frames(60)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 70.0
	level.add_child(cam)
	cam.current = true
	_hide_ui(level)
	var player: PlayerController = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	player.visible = false
	await _view(cam, terrain, Vector3(base.x + 2.7, sy + 4.5, base.y + 3.0), Vector3(base.x + 2.7, sy - 2.0, base.y), "steps")
	await _view(cam, terrain, Vector3(bowl.x, sy + 2.6, bowl.y + 3.0), Vector3(bowl.x, sy - 0.8, bowl.y), "bowl")
	await _view(cam, terrain, Vector3(shaft.x + 0.3, sy + 1.8, shaft.y + 1.6), Vector3(shaft.x, sy - 8.0, shaft.y), "shaft")
	await _view(cam, terrain, Vector3(base.x - 3.0, sy + 6.0, base.y + 10.0), Vector3(base.x + 5.0, sy - 1.0, base.y + 1.0), "wide")
	# Inside the deepest stepped hole, looking at its wall (where Avery saw lag).
	var deep: Vector3 = Vector3(base.x + 3.0 * 1.8, sy - 2.2, base.y + 0.5)
	await _view(cam, terrain, deep, deep + Vector3(-0.6, -0.9, -1.0), "in_hole")
	if OS.get_cmdline_user_args().has("perf"):
		await _perf(terrain)
	tree.quit()


# Average frame time with the camera where it is now, for a few settings.
func _perf(terrain: PitTerrain) -> void:
	var mat: ShaderMaterial = terrain.material as ShaderMaterial
	for d: int in [2, 1, 0]:
		mat.set_shader_parameter(&"detail", d)
		print("PERF detail %d: %.1f ms" % [d, await _frame_ms(40)])
	mat.set_shader_parameter(&"detail", 2)
	terrain.visible = false
	print("PERF ice hidden: %.1f ms" % await _frame_ms(40))
	terrain.visible = true
	var tris: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var draws: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var chunk_tris: int = 0
	var near_tris: int = 0
	var cam_local: Vector3 = terrain.to_local(terrain.get_viewport().get_camera_3d().global_position)
	for n: Node in terrain.get_children():
		if n is IceChunk:
			var ch: IceChunk = n as IceChunk
			chunk_tris += ch.triangle_count()
			var c: Vector3 = (Vector3(ch.coord) + Vector3.ONE * 0.5) * terrain.volume.chunk_cells * terrain.volume.cell_size
			if c.distance_to(cam_local) < 8.0:
				near_tris += ch.triangle_count()
	print("PERF chunk triangles %d (within 8 m %d)" % [chunk_tris, near_tris])
	for s: Node in terrain.get_children():
		if s is Specimen:
			(s as Node3D).visible = false
	print("PERF finds hidden: %.1f ms" % await _frame_ms(40))
	print("PERF triangles %d, draw calls %d, chunks %s" % [tris, draws, terrain.get_child_count()])
	print("PERF ", " | ".join(terrain.debug_lines()))


func _frame_ms(n: int) -> float:
	await _frames(10)
	var t0: int = Time.get_ticks_usec()
	await _frames(n)
	return float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)


func _view(cam: Camera3D, terrain: PitTerrain, from: Vector3, at: Vector3, name: String) -> void:
	cam.global_position = terrain.to_global(from)
	cam.look_at(terrain.to_global(at))
	await _frames(8)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(_prefix + name + ".png")
	tree.root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _hide_ui(level: Node) -> void:
	for n: Node in level.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame
