extends RefCounted
## Steps of tools/lag_probe.gd (see there).

const SEED: int = 1204914878  # Avery's pit from the bug report
const STANDARD: int = 1

var root: Window = null
var _tree: SceneTree = null
var _level: Node3D = null
var _terrain: PitTerrain = null


## Runs the probe and quits `tree`.
func run(tree: SceneTree) -> void:
	_tree = tree
	root = tree.root
	var seconds: float = 8.0
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		seconds = args[0].to_float()
	SaveService.save_dir = "user://probe_saves"
	_level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_level)
	for i: int in 3:
		await _tree.process_frame
	GameSession.pit.host_start_pit(SEED, STANDARD)
	_terrain = GameSession.ice.block as PitTerrain
	_terrain.rebuild_all_now()
	(_level.get_node("%CheatConsole") as CheatConsole).execute("unlock_tools")
	var room: Vector3 = _dig_room(Vector2(20.0, 27.0), 4.2)
	_terrain.rebuild_all_now()
	var player: PlayerController = _level.find_child("1", true, false) as PlayerController
	player.teleport_to(_terrain.to_global(room + Vector3(0.0, 0.1, 0.0)))
	for i: int in 30:
		await _tree.process_frame
	print("room floor at %.1f m deep; chunks %d" % [_terrain.surface_y() - room.y, _terrain._chunks.size()])
	var air: PitAirMap = _terrain.air_map
	var t0: int = Time.get_ticks_msec()
	air.update_now(_terrain.to_local(player.camera.global_position))
	await _tree.process_frame
	print("air map pass %d ms on the main thread (waiting); %s" % [Time.get_ticks_msec() - t0, air.debug_lines()[0]])
	var by: Dictionary = {}
	var rim: Array[Vector3i] = _terrain.volume.rim_chunks()
	for key: Vector3i in _terrain.meshed_chunks():
		var ch: IceChunk = _terrain._chunks[key]
		var kind: String = "hidden" if not ch.is_drawn() else ("rim" if key in rim else ("buried-limited" if ch.is_distance_limited() else ("changed" if _terrain.volume.is_changed(key) else "neighbour")))
		by[kind] = by.get(kind, 0) + ch.triangle_count()
	print("ice triangles by kind: ", by)
	var geo: Dictionary = {}
	for g: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var top: Node = mi
		while top.get_parent() != _level and top.get_parent() != root and top.get_parent() != null:
			top = top.get_parent()
		var n: int = 0
		for si: int in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			n += idx.size() / 3 if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		geo[top.name] = geo.get(top.name, 0) + n
	print("visible triangles by level node: ", geo)
	if DisplayServer.get_name() != "headless":
		for on: bool in [false, true]:
			air.enabled = on
			air.drawn_changed.emit()
			print("-- sealed pockets %s" % ("hidden (after)" if on else "drawn (before)"))
			if OS.get_cmdline_user_args().has("overdraw"):
				await overdraw_probe(room, player, on)
			else:
				await render_probe(room, player)
	else:
		await _measure("standing still", 2.0, room, false)
		await _measure("sawing the wall", seconds, room, true)
		var overlay: DebugOverlay = _level.find_child("DebugOverlay", true, false) as DebugOverlay
		if overlay != null:
			overlay.visible = true
			await _measure("sawing with F3 open", seconds, room, true)
			for panel: Dictionary in overlay._panels:
				var t: int = Time.get_ticks_usec()
				(panel["lines"] as Callable).call()
				var ms: float = (Time.get_ticks_usec() - t) / 1000.0
				if ms > 0.3:
					print("  F3 panel %s: %.1f ms" % [panel["title"], ms])
		print(air.debug_lines()[0])
	SaveService.delete_save()
	_tree.quit()


# Digs a 3 x 3 m room `depth` m down at pit-space (x, z); returns its floor middle.
func _dig_room(at: Vector2, depth: float) -> Vector3:
	var top: float = _terrain.surface_y()
	var seed: int = 1
	var y: float = top
	while y > top - depth:
		for dx: float in [-1.2, -0.6, 0.0, 0.6, 1.2]:
			for dz: float in [-1.2, -0.6, 0.0, 0.6, 1.2]:
				GameSession.ice.host_carve_exact(CarveOp.create(Vector3(at.x + dx, y, at.y + dz), 0.5, 0.0, seed, 0.0, 0.0))
				seed += 1
		y -= 0.35
	return Vector3(at.x, _terrain.floor_height(at.x, at.y, top), at.y)


func _measure(label: String, seconds: float, room: Vector3, saw: bool) -> void:
	var frames: Array[Dictionary] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var cooldown: float = ToolCatalog.get_tool(&"hand_saw").swing_cooldown
	var next_swing: float = 0.0
	var t_end: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	var last: int = Time.get_ticks_usec()
	var swings: int = 0
	while Time.get_ticks_msec() < t_end:
		var swing_ms: float = 0.0
		var now: float = Time.get_ticks_msec() / 1000.0
		if saw and now >= next_swing:
			next_swing = now + cooldown
			GameSession.inventory.host_remove_ice(1, 99999.0)
			GameSession.ice._last_swing_msec.clear()
			var h: float = rng.randf_range(0.3, 1.8)
			var side: float = rng.randf_range(-1.0, 1.0)
			var hit: Vector3 = room + Vector3(side, h, 1.45)
			var t0: int = Time.get_ticks_usec()
			GameSession.ice.request_carve(_terrain.to_global(hit), Vector3(0, 0, 1), &"hand_saw")
			swing_ms = (Time.get_ticks_usec() - t0) / 1000.0
			swings += 1
		await _tree.process_frame
		var t: int = Time.get_ticks_usec()
		frames.append({
			"ms": (t - last) / 1000.0,
			"swing": swing_ms,
			"process": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			"physics": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			"swap": _terrain.last_frame_apply_ms,
			"pending": _terrain.pending_rebuilds(),
		})
		_terrain.last_frame_apply_ms = 0.0
		last = t
	frames.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ms"] > b["ms"])
	var total: float = 0.0
	for f: Dictionary in frames:
		total += f["ms"]
	print("== %s: %d frames, %d swings, average %.1f ms" % [label, frames.size(), swings, total / maxf(frames.size(), 1)])
	for i: int in mini(8, frames.size()):
		var f: Dictionary = frames[i]
		print("  frame %.1f ms: swing %.1f, process %.1f, physics %.1f, mesh swap %.1f, pending %d" % [
			f["ms"], f["swing"], f["process"], f["physics"], f["swap"], f["pending"]])


## Rendering cost looking at the room's wall (needs a real renderer, not --headless).
func render_probe(room: Vector3, player: PlayerController) -> void:
	var vp: Viewport = root
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	player.set_input_enabled(false)
	var cam: Camera3D = player.camera
	for view: Array in [["wall", Vector3(0, 1.2, 1.45)], ["down at floor", Vector3(0.3, -0.5, 0.4)], ["up out", Vector3(0, 6, 0.5)]]:
		var off: Vector3 = view[1]
		var target: Vector3 = _terrain.to_global(room + off)
		cam.look_at(target)
		await _frames(15)
		var gpu: float = 0.0
		var cpu: float = 0.0
		var n: int = 20
		var t0: int = Time.get_ticks_usec()
		for i: int in n:
			await _tree.process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid())
		var wall: float = (Time.get_ticks_usec() - t0) / 1000.0 / n
		print("RENDER %s: frame %.1f ms, gpu %.1f ms, render cpu %.1f ms, draw calls %d, triangles %d" % [view[0], wall, gpu / n, cpu / n,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


## Average layers of ice drawn per pixel in each view (overdraw debug view).
func overdraw_probe(room: Vector3, player: PlayerController, on: bool) -> void:
	player.set_input_enabled(false)
	root.debug_draw = Viewport.DEBUG_DRAW_OVERDRAW
	for view: Array in [["wall", Vector3(0, 1.2, 1.45)], ["down at floor", Vector3(0.3, -0.5, 0.4)], ["out across the pit", Vector3(0, 2.5, 3.0)]]:
		var off: Vector3 = view[1]
		player.camera.look_at(_terrain.to_global(room + off))
		await _frames(8)
		var name: String = view[0]
		var img: Image = root.get_texture().get_image()
		img.save_png("/tmp/overdraw_%s_%s.png" % [name.replace(" ", "_"), "after" if on else "before"])
		var sum: float = 0.0
		var n: int = 0
		for y: int in range(0, img.get_height(), 4):
			for x: int in range(0, img.get_width(), 4):
				var c: Color = img.get_pixel(x, y)
				sum += c.r + c.g + c.b
				n += 1
		print("OVERDRAW %s: mean brightness %.3f" % [view[0], sum / n])
	root.debug_draw = Viewport.DEBUG_DRAW_DISABLED


func _frames(n: int) -> void:
	for i: int in n:
		await _tree.process_frame
