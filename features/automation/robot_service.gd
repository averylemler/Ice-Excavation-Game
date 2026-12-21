class_name RobotService
extends Node
## Host authority for Ice Robots (Avery): placed on a spot in the pit, a
## robot bores straight down, bite by bite, until it reaches the bottom. It
## never cuts the shell of ice it leaves around every find, so the player
## still frees finds by hand. Its ice goes into its bin; with a Hopper placed
## it launches the ice up to the hopper in chunks you can watch fly. Without
## one (or when the hopper is full) the bin fills and the robot waits; press E
## on it to empty the bin into your pack. Runs only while the game runs.
## request_* -> _apply_* (host) -> _on_*_applied (every PC). Robot spots are
## pit space. Saved as section "robots", reset by a new pit.
## Must NOT change money or packs except through the host_* calls of other services.

## Every PC: the robot list changed (placed, picked up, dug, bin changed).
signal robots_changed()
## Every PC: robot `index` threw `amount` litres to the hopper; it lands in `seconds`.
## `to` is the hopper it aimed at (world, where it stands).
signal launched(index: int, amount: float, seconds: float, to: Vector3)

@export var config: AutomationConfig

## Each: {"spot": Vector2 (pit x, z), "top": float, "dig_y": float (pit y of
## the bore's bottom), "bin": float (litres), "done": bool}.
var robots: Array[Dictionary] = []
## Host: litres dug this session (debug).
var dug_litres: float = 0.0
## Cheat `robot_speed`: digging runs this many times faster.
var speed_multiplier: float = 1.0

var _terrain: PitTerrain = null
var _pit: PitConfig = null
var _hopper: HopperService = null
# Host only, per robot.
var _bin_value: Array[float] = []
var _progress: Array[float] = []
var _launch_wait: Array[float] = []


## The pit to dig and the hoppers to launch at. Called by the level.
func setup(terrain: PitTerrain, pit: PitConfig, hopper: HopperService) -> void:
	_terrain = terrain
	_pit = pit
	_hopper = hopper


## How many robots the team may have working (one per robot upgrade owned).
func robot_limit() -> int:
	var count: int = 0
	for id: StringName in config.robot_upgrades:
		if GameSession.upgrades != null and GameSession.upgrades.is_owned(id):
			count += 1
	return count


## World position of robot `index` (the bottom of its bore). Every PC.
func robot_world(index: int) -> Vector3:
	var robot: Dictionary = robots[index]
	var spot: Vector2 = robot["spot"]
	var dig_y: float = robot["dig_y"]
	return _terrain.to_global(Vector3(spot.x, dig_y, spot.y))


## False at night when robot `index` has no light nearby (no lamppost, and
## the team has no Robot Floodlights): it waits for morning. Every PC.
func works_now(index: int) -> bool:
	var lit: bool = GameSession.upgrades != null and GameSession.upgrades.is_owned(config.floodlight_upgrade)
	return lit or AutomationWork.works(robot_world(index))


## Depth (m below the original surface) of robot `index`.
func robot_depth(index: int) -> float:
	var dig_y: float = robots[index]["dig_y"]
	return _terrain.surface_y() - dig_y


## What robot `index` is doing, for its sign and prompt.
func status_text(index: int) -> String:
	var robot: Dictionary = robots[index]
	var bin: float = robot["bin"]
	if robot["done"] and bin <= 0.01:
		return "Done: reached the bottom"
	if bin >= config.bin_capacity - 0.01:
		return "Bin full: waiting for the hopper" if _hopper.placed else "Bin full: press E or set up a Hopper"
	if not works_now(index):
		return "Stopped for the night: put a lamppost near it"
	return "Digging %.1f m down" % robot_depth(index)


## Asks to put a robot where `aim_world` (a point on the ice) is.
func request_place(aim_world: Vector3) -> void:
	if Net.is_host():
		_apply_place(Net.local_peer_id(), aim_world)
	else:
		_rpc_place.rpc_id(Net.HOST_PEER_ID, aim_world)


## Asks to pick robot `index` up (its bin goes to the hopper, if placed).
func request_pick_up(index: int) -> void:
	if Net.is_host():
		_apply_pick_up(Net.local_peer_id(), index)
	else:
		_rpc_pick_up.rpc_id(Net.HOST_PEER_ID, index)


## Asks to tip robot `index`'s bin into the caller's pack.
func request_empty_bin(index: int) -> void:
	if Net.is_host():
		_apply_empty_bin(Net.local_peer_id(), index)
	else:
		_rpc_empty_bin.rpc_id(Net.HOST_PEER_ID, index)


## HOST ONLY, cheat `robot_dig`: every robot cuts `bites` bites now. The ice
## of bites that don't fit in a bin is thrown away.
func host_dig_now(bites: int) -> void:
	assert(Net.is_host())
	for b: int in bites:
		for i: int in robots.size():
			var bin: float = robots[i]["bin"]
			if bin >= config.bin_capacity - 0.01:
				_set_bin(i, 0.0)
				_bin_value[i] = 0.0
			_apply_dig(i, 1.0e9)


## HOST ONLY: takes up to `amount` litres out of the fullest bin (a hauling
## bear, WorkerService._apply_haul). Returns (litres, value).
func host_take_from_fullest_bin(amount: float) -> Vector2:
	assert(Net.is_host())
	var best: int = -1
	var most: float = 0.01
	for i: int in robots.size():
		var bin: float = robots[i]["bin"]
		if bin > most:
			best = i
			most = bin
	return host_take_from_bin(best, amount) if best >= 0 else Vector2.ZERO


## HOST ONLY: takes up to `amount` litres out of robot `index`'s bin (a
## hauler bear that walked there). Returns (litres, value).
func host_take_from_bin(index: int, amount: float) -> Vector2:
	assert(Net.is_host())
	if index < 0 or index >= robots.size():
		return Vector2.ZERO
	var bin: float = robots[index]["bin"]
	if bin <= 0.01:
		return Vector2.ZERO
	var take: float = minf(bin, amount)
	var value: float = _bin_value[index] * take / bin
	_bin_value[index] -= value
	_set_bin(index, bin - take)
	return Vector2(take, value)


func _process(delta: float) -> void:
	if not Net.is_host() or _terrain == null:
		return
	for i: int in robots.size():
		if works_now(i):  # at night only with a light nearby (Avery)
			_apply_dig(i, delta)
		_launch_wait[i] -= delta
		if _launch_wait[i] <= 0.0:
			_launch_wait[i] = config.launch_seconds
			_apply_launch(i)


## Every PC, when a new pit is built: no robots in the pit.
func reset_for_new_pit() -> void:
	load_snapshot({})


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"robots": robots.duplicate(true), "bin_values": _bin_value.duplicate()}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var list: Array = data.get("robots", [])
	var values: Array = data.get("bin_values", [])
	_on_robots_applied(list)
	for i: int in mini(values.size(), _bin_value.size()):
		_bin_value[i] = values[i]


## Lines for the debug overlay's "Ice robots" panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["robots %d / %d, dug %.0f L this session (host)" % [
		robots.size(), robot_limit(), dug_litres]])
	for i: int in robots.size():
		var robot: Dictionary = robots[i]
		var dig_y: float = robot["dig_y"]
		var layer: int = _terrain.layer_index_at(dig_y)
		lines.append("#%d at %s: %.1f m deep, layer %d, %.1f L/s, bin %.0f / %.0f L%s" % [i,
			(robot["spot"] as Vector2).snapped(Vector2.ONE * 0.1), robot_depth(i), layer + 1,
			RobotBore.rate(config, _pit.layers[layer].value_multiplier), robot["bin"], config.bin_capacity,
			", DONE" if robot["done"] else ""])
	return lines


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place(aim_world: Vector3) -> void:
	if Net.is_host():
		_apply_place(multiplayer.get_remote_sender_id(), aim_world)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_pick_up(index: int) -> void:
	if Net.is_host():
		_apply_pick_up(multiplayer.get_remote_sender_id(), index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_empty_bin(index: int) -> void:
	if Net.is_host():
		_apply_empty_bin(multiplayer.get_remote_sender_id(), index)


## HOST ONLY.
func _apply_place(peer_id: int, aim_world: Vector3) -> void:
	if robot_limit() == 0:
		Net.notify_peer(peer_id, "Buy an Ice Robot in the shop first.")
		return
	if robots.size() >= robot_limit():
		Net.notify_peer(peer_id, "All your robots are working. Press G on one to pick it up.")
		return
	var local: Vector3 = _terrain.to_local(aim_world)
	var spot: Vector2 = Vector2(local.x, local.z)
	var others: Array[Vector2] = []
	for robot: Dictionary in robots:
		others.append(robot["spot"])
	var why: String = RobotBore.refuse_reason(_pit, config, spot, others)
	if why != "":
		Net.notify_peer(peer_id, why)
		return
	var top: float = RobotBore.start_y(_terrain, spot)
	var list: Array[Dictionary] = robots.duplicate(true)
	list.append({"spot": spot, "top": top, "dig_y": top, "bin": 0.0, "done": top <= RobotBore.bottom_y(_pit, config)})
	_set_robots(list)
	_bin_value[list.size() - 1] = 0.0
	Net.notify_peer(peer_id, "Ice Robot placed. It digs straight down to the bottom%s." % [
		"" if _hopper.placed else " (set up a Hopper beside the pit so it can launch its ice)"])


## HOST ONLY.
func _apply_pick_up(peer_id: int, index: int) -> void:
	if index < 0 or index >= robots.size():
		return
	var bin: float = robots[index]["bin"]
	if bin > 0.01 and not _hopper.placed:
		Net.notify_peer(peer_id, "Empty its bin first (E), or set up a Hopper.")
		return
	if bin > 0.01 and not _hopper.host_add(bin, _bin_value[index], robot_world(index)):
		Net.notify_peer(peer_id, "Every hopper is full. Empty its bin first (E).")
		return
	var list: Array[Dictionary] = robots.duplicate(true)
	list.remove_at(index)
	_bin_value.remove_at(index)
	var values: Array[float] = _bin_value.duplicate()
	_set_robots(list)
	_bin_value = values
	Net.notify_peer(peer_id, "Robot picked up. Press G on the ice to put it somewhere else.")


## HOST ONLY.
func _apply_empty_bin(peer_id: int, index: int) -> void:
	if index < 0 or index >= robots.size():
		return
	var bin: float = robots[index]["bin"]
	var room: float = GameSession.inventory.get_capacity() - GameSession.inventory.get_litres(peer_id)
	var take: float = minf(bin, room)
	if take <= 0.01:
		Net.notify_peer(peer_id, "Your pack is full." if bin > 0.01 else "The robot's bin is empty.")
		return
	var value: float = _bin_value[index] * take / bin
	GameSession.inventory.host_add_ice(peer_id, take, value)
	_bin_value[index] -= value
	_set_bin(index, bin - take)


## HOST ONLY. Robot `index` digs for `delta` seconds; a bite is cut when enough work is done.
func _apply_dig(index: int, delta: float) -> void:
	var robot: Dictionary = robots[index]
	var bin: float = robot["bin"]
	var done: bool = robot["done"]
	if done or bin >= config.bin_capacity - 0.01:
		return
	var dig_y: float = robot["dig_y"]
	var layer: PitLayer = _pit.layers[_terrain.layer_index_at(dig_y - config.bite_depth * 0.5)]
	_progress[index] += RobotBore.rate(config, layer.value_multiplier) * delta * speed_multiplier * _upgrade_speed()
	if _progress[index] < RobotBore.bite_litres(config):
		return
	_progress[index] = 0.0
	var spot: Vector2 = robot["spot"]
	var result: IceCarveResult = GameSession.ice.host_machine_carve(RobotBore.bite_op(config, spot, dig_y))
	dug_litres += result.total_litres()
	_bin_value[index] += result.value_litres
	var list: Array[Dictionary] = robots.duplicate(true)
	var next_y: float = dig_y - config.bite_depth
	list[index]["dig_y"] = next_y
	list[index]["bin"] = bin + result.total_litres()
	list[index]["done"] = next_y - config.bite_depth < RobotBore.bottom_y(_pit, config)
	_set_robots(list)


## HOST ONLY. Robot `index` throws a chunk of its bin to the nearest hopper
## with room, if there is one.
func _apply_launch(index: int) -> void:
	var bin: float = robots[index]["bin"]
	if bin <= 0.01 or not _hopper.placed:
		return
	var amount: float = minf(bin, config.chunk_litres)
	var from: Vector3 = robot_world(index)
	var target: int = _hopper.host_target(from, amount)
	if target < 0:
		return
	var value: float = _bin_value[index] * amount / bin
	_bin_value[index] -= value
	var to: Vector3 = _hopper.hoppers[target]["pos"]
	var seconds: float = config.flight_base_seconds + config.flight_seconds_per_metre * from.distance_to(to)
	_hopper.host_catch_later(target, amount, value, seconds)
	_set_bin(index, bin - amount)
	launched.emit(index, amount, seconds, to)
	_on_launched_remote.rpc(index, amount, seconds, to)


func _set_robots(list: Array[Dictionary]) -> void:
	_on_robots_applied(list)
	_on_robots_applied_remote.rpc(list)


func _set_bin(index: int, bin: float) -> void:
	var list: Array[Dictionary] = robots.duplicate(true)
	list[index]["bin"] = maxf(bin, 0.0)
	_set_robots(list)


@rpc("authority", "call_remote", "reliable")
func _on_robots_applied_remote(list: Array) -> void:
	_on_robots_applied(list)


@rpc("authority", "call_remote", "reliable")
func _on_launched_remote(index: int, amount: float, seconds: float, to: Vector3) -> void:
	launched.emit(index, amount, seconds, to)


## Every PC.
func _on_robots_applied(list: Array) -> void:
	robots.assign(list)
	_bin_value.resize(robots.size())
	_progress.resize(robots.size())
	_launch_wait.resize(robots.size())
	robots_changed.emit()


# Automation upgrades that speed robots up (StatIds.ROBOT_DIG_SPEED).
func _upgrade_speed() -> float:
	return GameSession.upgrades.get_stat(StatIds.ROBOT_DIG_SPEED, 1.0) if GameSession.upgrades != null else 1.0
