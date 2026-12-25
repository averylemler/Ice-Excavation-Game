class_name SpeedRig
extends RefCounted
## The pit level as the speed test's places see it: loads a fresh pit with a
## fixed seed, digs rooms, points the player and walks them. Dev tool: digs with
## host carves and cheats, never touches the player's own save (SpeedRunner
## points SaveService elsewhere first).

const LEVEL: String = "res://levels/pit_site.tscn"
const MAX_LOAD_MSEC: int = 60000

var tree: SceneTree = null
var level: Node3D = null
var terrain: PitTerrain = null
var player: PlayerController = null
## How long making the pit held the game up (ms): the loading screen.
var new_pit_ms: float = 0.0
## How long until every bit of ice also had its mesh (ms); most of it happens
## in the background while you already play.
var all_ice_ms: float = 0.0

var _console: CheatConsole = null
var _carve_seed: int = 1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Loads the level under `parent` with a fresh pit, at noon, with every tool
## and no cold or cave-ins. Waits until the loading screen is gone.
func open(parent: Node, target: SpeedTarget) -> void:
	tree = parent.get_tree()
	SaveService.delete_save()
	seed(target.pit_seed)
	level = (load(LEVEL) as PackedScene).instantiate() as Node3D
	parent.add_child(level)
	# At once: the level waits two frames before making a random pit of its
	# own, and gives up if another one started meanwhile.
	var t0: int = Time.get_ticks_usec()
	GameSession.pit.host_start_pit(target.pit_seed, target.pit_size)
	new_pit_ms = (Time.get_ticks_usec() - t0) / 1000.0
	terrain = GameSession.ice.block as PitTerrain
	await meshed()
	all_ice_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_console = level.get_node("%CheatConsole") as CheatConsole
	player = level.find_child("1", true, false) as PlayerController
	for line: String in ["unlock_tools", "cold_off", "cave_ins_off", "time noon", "time_speed 0"]:
		cheat(line)
	var deadline: int = Time.get_ticks_msec() + MAX_LOAD_MSEC
	while not player.input_enabled and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	player.set_process_unhandled_input(false)  # a bumped mouse must not turn the view
	player.tool_user.set_process_unhandled_input(false)


## Waits until every changed bit of ice has its new mesh.
func meshed() -> void:
	var deadline: int = Time.get_ticks_msec() + MAX_LOAD_MSEC
	while terrain.pending_rebuilds() > 0 and Time.get_ticks_msec() < deadline:
		await tree.process_frame


## Starts a place: standing still at noon, with the same row of random numbers
## whatever was played before it.
func start_place() -> void:
	stop_walking()
	cheat("time noon")
	_rng.seed = 1


## Closes the level.
func close() -> void:
	stop_walking()
	level.queue_free()
	await frames(3)
	SaveService.delete_save()


## Runs a cheat console line.
func cheat(line: String) -> String:
	return _console.execute(line)


## Waits `count` frames.
func frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


## The next number of this place's fixed random row, between `from` and `to`.
func random(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


## Cuts one chip at a pit-space point, whatever the ice is.
func chip(at: Vector3, radius: float, rough: float) -> void:
	GameSession.ice.host_carve_exact(CarveOp.create(at, radius, rough, _carve_seed, 0.0, 0.0))
	_carve_seed += 1


## Digs a room with rough walls straight down from the surface: `half` metres
## to each side of (x, z), `depth` deep, in chips of `radius`. Await it: it
## waits for the ice meshes. Returns its floor middle (pit space).
func dig_room(at: Vector2, half: float, depth: float, radius: float = 0.55) -> Vector3:
	var top: float = terrain.surface_y()
	var spread: float = half - radius * 0.5
	var count: int = ceili(spread * 2.0 / (radius * 1.1))
	var y: float = top
	while y > top - depth:
		for i: int in count + 1:
			for j: int in count + 1:
				var x: float = at.x - spread + spread * 2.0 * i / count
				var z: float = at.y - spread + spread * 2.0 * j / count
				chip(Vector3(x, y, z), radius, 0.2)
		y -= radius * 0.75
	await meshed()
	return Vector3(at.x, terrain.floor_height(at.x, at.y, top), at.y)


## Stands the player at a pit-space floor point.
func stand_at(floor_point: Vector3) -> void:
	player.teleport_to(terrain.to_global(floor_point + Vector3.UP * 0.1))


## Turns the player and tilts the view (radians; pitch down is negative).
func look(yaw: float, pitch: float) -> void:
	player.rotation.y = yaw
	player.head.rotation.x = pitch


## Turns the player to look at a world point.
func look_at(point: Vector3) -> void:
	var to: Vector3 = point - player.camera.global_position
	look(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))


## Holds W, and Space too if `jump`.
func walk(jump: bool = false) -> void:
	Input.action_press(InputActions.MOVE_FORWARD)
	if jump:
		Input.action_press(InputActions.JUMP)
	else:
		Input.action_release(InputActions.JUMP)


## Lets go of the keys.
func stop_walking() -> void:
	Input.action_release(InputActions.MOVE_FORWARD)
	Input.action_release(InputActions.JUMP)


## The first ice from the player's eyes along where they look, within `reach`
## (world space), or Vector3.INF.
func ice_ahead(reach: float) -> Vector3:
	var from: Vector3 = terrain.to_local(player.camera.global_position)
	var dir: Vector3 = -player.camera.global_basis.z
	var d: float = 0.2
	while d < reach:
		var p: Vector3 = from + dir * d
		if terrain.sample(p) < 0.0:
			return terrain.to_global(p)
		d += 0.05
	return Vector3.INF
