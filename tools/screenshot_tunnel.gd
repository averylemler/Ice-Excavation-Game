extends RefCounted
## Steps for tools/screenshot.gd in "tunnel" mode: digs a shaft and then a
## side tunnel the way a player does (many pickaxe hits aimed around the face
## of the tunnel), takes shots inside it, and walks the player through it.
## Used to judge how smooth dug ice is (DECISIONS "Smooth digging").
##   godot --path . -s res://tools/screenshot.gd -- /tmp/shots tunnel [blend ratio] [smooth passes]
## The optional numbers override carve_blend_ratio and carve_smooth_passes in
## data/ice_config.tres (0 0 = the old sharp look).

## The tool the simulated player digs with.
const TOOL_ID: StringName = &"steel_pickaxe"
## Tunnel length (m) and how deep below the surface its floor is.
const LENGTH: float = 3.5
const DEPTH: float = 3.8
## Hits per step forward, and how far a step is.
const HITS_PER_STEP: int = 24
const FLOOR_HITS_PER_STEP: int = 6
const STEP: float = 0.12
## Eye height above the floor and how far the pick reaches.
const EYE: float = 1.6
const REACH: float = 2.2

var tree: SceneTree = null
var _out_dir: String = ""


## Digs, shoots and walks; prints "walk: x m" (how far the player got in 4 s).
func run(p_tree: SceneTree, out_dir: String, blend_ratio: float, smooth_passes: int) -> void:
	tree = p_tree
	_out_dir = out_dir
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	GameSession.pit.host_start_pit(4242)
	var terrain: PitTerrain = GameSession.ice.block as PitTerrain
	if blend_ratio >= 0.0:
		terrain.ice_config.carve_blend_ratio = blend_ratio
		terrain.ice_config.carve_smooth_passes = smooth_passes
	var tool: ToolDefinition = ToolCatalog.get_tool(TOOL_ID)
	var floor_y: float = terrain.surface_y() - DEPTH
	var start: Vector3 = Vector3(6.0, floor_y, 6.0)
	_dig_shaft(terrain, start)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 99
	var seed: int = 1
	var at: Vector3 = start
	var t0: int = Time.get_ticks_msec()
	var litres: Array[float] = [0.0]
	GameSession.ice.carve_applied.connect(func(_op: CarveOp, result: IceCarveResult, _peer: int) -> void:
		litres[0] += result.total_litres())
	while start.z - at.z < LENGTH:
		for i: int in HITS_PER_STEP:
			seed = _swing(terrain, tool, at + Vector3(0.0, EYE, 0.0), rng, seed, -1.3, 0.55)
		for i: int in FLOOR_HITS_PER_STEP:  # players also clear the floor in front of their feet
			seed = _swing(terrain, tool, at + Vector3(0.0, EYE, 0.0), rng, seed, -1.45, -1.0)
		at.z -= STEP
	print("dug %d hits in %d ms, %.0f L" % [seed, Time.get_ticks_msec() - t0, litres[0]])
	_print_profile(terrain, start)
	terrain.rebuild_all_now()
	await _frames(20)
	var player: PlayerController = (level.get_node("%PlayerSpawner") as PlayerSpawner).get_local_player()
	player.noclip = true
	player.rotation.y = 0.0
	player.teleport_to(terrain.to_global(start + Vector3(0.0, 0.1, 0.3)))
	player.head.rotation.x = -0.05
	await _frames(20)
	await _shot("t1_along_tunnel")
	player.head.rotation.x = -0.9
	await _frames(5)
	await _shot("t2_tunnel_floor")
	player.teleport_to(terrain.to_global(Vector3(start.x, floor_y + 0.1, start.z - LENGTH + 0.6)))
	player.head.rotation.x = 0.0
	await _frames(5)
	await _shot("t3_tunnel_face")
	# Walk test: hold W from the shaft for 4 seconds.
	player.noclip = false
	player.teleport_to(terrain.to_global(start + Vector3(0.0, 0.3, 0.2)))
	player.head.rotation.x = 0.0
	await _frames(30)
	var from: Vector3 = player.global_position
	Input.action_press(InputActions.MOVE_FORWARD)
	await tree.create_timer(4.0).timeout
	Input.action_release(InputActions.MOVE_FORWARD)
	print("walk: %.2f m" % (from.z - player.global_position.z))
	tree.quit()


# Floor and ceiling heights (m above the tunnel floor) along the tunnel centre.
func _print_profile(terrain: PitTerrain, start: Vector3) -> void:
	var line: PackedStringArray = PackedStringArray()
	var z: float = 0.0
	while z < LENGTH:
		var p: Vector3 = start + Vector3(0.0, EYE, -z)
		var lo: float = 0.0
		while terrain.sample(p + Vector3(0.0, -lo, 0.0)) > 0.0 and lo < 3.0:
			lo += 0.02
		var hi: float = 0.0
		while terrain.sample(p + Vector3(0.0, hi, 0.0)) > 0.0 and hi < 3.0:
			hi += 0.02
		line.append("%.1f:%.2f/%.2f" % [z, EYE - lo, EYE + hi])
		z += 0.25
	print("profile (z: floor/ceiling): ", " ".join(line))


# A 1.6 m wide shaft from the surface down to the tunnel floor at `bottom`.
func _dig_shaft(terrain: PitTerrain, bottom: Vector3) -> void:
	var r: float = 0.45
	var y: float = terrain.surface_y()
	var seed: int = 700000
	while y > bottom.y - 0.2:
		for dx: float in [-r, 0.0, r]:
			for dz: float in [-r, 0.0, r]:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(bottom.x + dx, y, bottom.z + dz), r, 0.1, seed, 0.0, 0.0))
				seed += 1
		y -= r


# One pickaxe hit from `eye` in a random direction ahead (like IceService._apply_carve).
# pitch_lo..pitch_hi: how far down/up the swing aims (radians).
func _swing(terrain: PitTerrain, tool: ToolDefinition, eye: Vector3, rng: RandomNumberGenerator, seed: int,
		pitch_lo: float, pitch_hi: float) -> int:
	var dir: Vector3 = Vector3(0.0, 0.0, -1.0) \
		.rotated(Vector3.RIGHT, rng.randf_range(pitch_lo, pitch_hi)) \
		.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
	var hit: Vector3 = Vector3.INF
	var d: float = 0.0
	while d < REACH:
		var p: Vector3 = eye + dir * d
		if terrain.sample(p) < 0.0:
			hit = p
			break
		d += 0.02
	if hit == Vector3.INF:
		return seed
	var radius: float = tool.brush_radius
	var op: CarveOp = CarveOp.create(hit + dir * radius * tool.bite_depth_ratio, radius, tool.roughness, seed)
	op.tier = CarveOp.ANY_TIER
	op.blend = terrain.chip_blend(radius)
	op.smooth_passes = terrain.chip_smooth_passes()
	GameSession.ice.host_carve_exact(op)
	return seed + 1


func _frames(n: int) -> void:
	for i: int in n:
		await tree.process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = tree.root.get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("saved ", path)
