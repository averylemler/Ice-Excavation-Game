class_name WorkerDiggers
extends Node
## Digger bears digging out finds (Avery): a digger walks to the nearest find
## nobody is on, bores a shaft beside it and clears the ice around it, but
## never the shell of ice around the find (ROBOT_TIER cuts stop there), so a
## cube of ice is left for the player to free. Then it runs to camp, jumps
## and waves ("I found something!"); E on it and it walks the player there
## along its path (ladders where needed). Once the find is freed it moves on
## to the next nearest. A digger on a player's dig mark bores that first
## (WorkerService). Each digger's job, per bear: {} or {"find": int, "phase":
## int (Phase), "plan": Array[{"spot": Vector2, "from", "to": float}] (pit
## space columns, the shaft first), "col": int, "dig_y": float, "walk":
## Dictionary (WorkerHaul walk, {} when standing), "beamed": bool}.
## Child "Diggers" of WorkerService. request_guide -> _apply_* (host) ->
## _on_jobs_applied (every PC). Saved inside WorkerService's section.

## Every PC: a digger's job changed.
signal jobs_changed()

enum Phase { MOVE, DIG, REPORT, WAVE, GUIDE, WAIT }
const PHASE_NAMES: PackedStringArray = ["walking to a find", "digging out a find", "running to camp",
	"waving at camp: found something!", "showing the way", "waiting by the find"]

var jobs: Array[Dictionary] = []

var _workers: WorkerService = null
var _terrain: PitTerrain = null
var _pit: PitConfig = null
var _progress: Array[float] = []  # host


## The service, ice and pit. Called by WorkerService.
func setup(workers: WorkerService, terrain: PitTerrain, pit: PitConfig) -> void:
	_workers = workers
	_terrain = terrain
	_pit = pit


## Bear `index`'s job, or {} (views).
func job(index: int) -> Dictionary:
	return jobs[index] if index < jobs.size() else {}


## Where digger `index` works or stands right now (world), or INF if it has no job.
func work_world(index: int) -> Vector3:
	var now: Dictionary = job(index)
	if now.is_empty():
		return Vector3.INF
	var phase: int = now["phase"]
	if phase == Phase.WAVE:
		return camp_spot(index)
	var plan: Array = now["plan"]
	var shaft: Dictionary = plan[0]
	var spot: Vector2 = shaft["spot"]
	var y: float = shaft["to"]  # the bottom of its shaft, where haulers meet it
	if phase == Phase.DIG and (now["col"] as int) == 0:
		y = now["dig_y"]
	return _terrain.to_global(Vector3(spot.x, y, spot.y))


## Where digger `index` waves at camp (world).
func camp_spot(index: int) -> Vector3:
	var side: Vector3 = Vector3((index % 4) * 0.9 - 1.35, 0.0, 0.0)
	if _workers.wave_at != Vector3.INF:
		return _workers.wave_at + side
	return _workers.shop_world() + side + Vector3(0.0, 0.0, 1.0)


## Asks digger `index`, waving at camp, to show the way to its find (E on it).
func request_guide(index: int) -> void:
	if Net.is_host():
		_apply_guide(Net.local_peer_id(), index)
	else:
		_rpc_guide.rpc_id(Net.HOST_PEER_ID, index)


## HOST ONLY: forgets digger `index`'s job (it was sent to a dig mark).
func host_drop(index: int) -> void:
	assert(Net.is_host())
	if index < jobs.size() and not jobs[index].is_empty():
		var list: Array[Dictionary] = jobs.duplicate(true)
		list[index] = {}
		_set_jobs(list)


## HOST ONLY, from WorkerService._process: digger `index` works `delta` s
## on a find. False if it has none and there is none to take (it bores its
## mark or sector instead).
func host_tick(index: int, delta: float) -> bool:
	assert(Net.is_host())
	_progress.resize(_workers.bears.size())
	if index >= jobs.size():
		return false
	if jobs[index].is_empty():
		var bear: Dictionary = _workers.bears[index]
		if bear["marked"] and not bear["done"]:
			return false
		return _apply_take_find(index, _workers.dig_world(index) if bear["marked"] else camp_spot(index))
	var now: Dictionary = jobs[index]
	var phase: int = now["phase"]
	var find: int = now["find"]
	if phase != Phase.DIG and phase != Phase.MOVE and GameSession.specimen.is_freed(find):
		_apply_take_find(index, work_world(index))  # dug out: on to the next one
		return true
	match phase:
		Phase.DIG:
			_apply_dig(index, delta)
		Phase.MOVE, Phase.REPORT, Phase.GUIDE:
			_apply_walk(index, delta)
		Phase.WAIT:
			pass
	return true


## Every PC, when the bear list changed: jobs of bears that aren't diggers
## any more go (all of them if a bear left, as the list shifted). Host sends.
func on_bears_changed() -> void:
	var bears: Array[Dictionary] = _workers.bears
	if not Net.is_host():
		jobs.resize(bears.size())
		return
	var list: Array[Dictionary] = jobs.duplicate(true)
	var changed: bool = list.size() > bears.size()
	if changed:
		list.clear()
	list.resize(bears.size())
	for i: int in bears.size():
		var role: int = bears[i]["role"]
		if role != WorkerService.Role.DIGGER and not list[i].is_empty():
			list[i] = {}
			changed = true
	if changed:
		_set_jobs(list)
	else:
		jobs = list


## Save data.
func get_snapshot() -> Array:
	return jobs.duplicate(true)


## Restores get_snapshot() data.
func load_snapshot(data: Array) -> void:
	_on_jobs_applied(data)


## One line for the "Bear workers" debug panel.
func debug_line(index: int) -> String:
	var now: Dictionary = job(index)
	if now.is_empty():
		return ""
	var phase: int = now["phase"]
	return ", find #%d: %s (column %d / %d)" % [(now["find"] as int) + 1, PHASE_NAMES[phase], (now["col"] as int) + 1,
		(now["plan"] as Array).size()]


@rpc("any_peer", "call_remote", "reliable")
func _rpc_guide(index: int) -> void:
	if Net.is_host():
		_apply_guide(multiplayer.get_remote_sender_id(), index)


## HOST ONLY. Digger `index` (at `from`, world) takes the nearest find
## nobody is digging and walks there. False if there is none.
func _apply_take_find(index: int, from: Vector3) -> bool:
	var find: int = WorkerFinds.nearest(GameSession.specimen, _terrain, _pit, _workers.config.dig, from, _claimed(index))
	var list: Array[Dictionary] = jobs.duplicate(true)
	if find < 0:
		if not list[index].is_empty():
			list[index] = {}
			_set_jobs(list)
		return false
	var plan: Array[Dictionary] = WorkerFinds.plan(GameSession.specimen.finds[find], _terrain, _pit, _workers.config,
		GameSession.robots.config.find_shell, _workers.shop_world())
	var first: Dictionary = plan[0]
	var spot: Vector2 = first["spot"]
	var from_y: float = first["from"]
	var start: Vector3 = _terrain.to_global(Vector3(spot.x, from_y, spot.y))
	list[index] = {"find": find, "phase": Phase.MOVE, "plan": plan, "col": 0, "dig_y": from_y,
		"walk": _walk(from, start), "beamed": false}
	_set_jobs(list)
	return true


## HOST ONLY. One bite of the current column; the next column, or off to
## camp once every column is dug.
func _apply_dig(index: int, delta: float) -> void:
	if _workers.pile_full(index):
		return
	var now: Dictionary = jobs[index]
	var dig: AutomationConfig = _workers.config.dig
	var plan: Array = now["plan"]
	var col: Dictionary = plan[now["col"]]
	var dig_y: float = now["dig_y"]
	var layer: PitLayer = _pit.layers[_terrain.layer_index_at(dig_y - dig.bite_depth * 0.5)]
	_progress[index] += RobotBore.rate(dig, layer.value_multiplier) * _workers.config.find_dig_multiplier * delta * _workers.upgrade(StatIds.BEAR_DIG_SPEED, 1.0)
	if _progress[index] < RobotBore.bite_litres(dig):
		return
	_progress[index] = 0.0
	var list: Array[Dictionary] = jobs.duplicate(true)
	var next: Dictionary = list[index]
	var spot: Vector2 = col["spot"]
	if not next["beamed"]:
		next["beamed"] = _workers.host_brace(_terrain.to_global(Vector3(spot.x, dig_y, spot.y)))
	var result: IceCarveResult = GameSession.ice.host_machine_carve(RobotBore.bite_op(dig, spot, dig_y))
	_workers.host_bite_ice(index, result.total_litres(), result.value_litres)
	dig_y -= dig.bite_depth
	if dig_y < (col["to"] as float):
		next["col"] = (next["col"] as int) + 1
		if (next["col"] as int) >= plan.size():
			_report(index, next)
		else:
			dig_y = plan[next["col"]]["from"]
	next["dig_y"] = dig_y
	_set_jobs(list)


## HOST ONLY. Walks on; at the end of the walk the next phase starts.
func _apply_walk(index: int, delta: float) -> void:
	var walk: Dictionary = jobs[index]["walk"]
	var t: float = (walk["t"] as float) + delta
	walk["t"] = t
	var climbs: Array = walk["climbs"]
	var reached: int = WorkerHaul.climbs_reached(_workers.config, walk, t)
	while (walk["placed"] as int) < reached:
		var climb: Dictionary = climbs[walk["placed"]]
		walk["placed"] = (walk["placed"] as int) + 1
		var foot: Vector3 = climb["foot"]
		var yaw: float = climb["yaw"]
		var height: float = climb["height"]
		if climb["new"] and GameSession.machines != null:
			GameSession.machines.host_place_bear_ladder(foot, yaw, height)
	var path: PackedVector3Array = walk["path"]
	if t < WorkerHaul.path_seconds(_workers.config, path):
		return
	var list: Array[Dictionary] = jobs.duplicate(true)
	var phase: int = list[index]["phase"]
	list[index]["walk"] = {}
	list[index]["phase"] = {Phase.MOVE: Phase.DIG, Phase.REPORT: Phase.WAVE, Phase.GUIDE: Phase.WAIT}[phase]
	_set_jobs(list)
	if phase == Phase.REPORT:
		for peer: int in Net.get_peers():
			Net.notify_peer(peer, "Bear %d found something! Press E on it at camp and it will show you the way." % (index + 1))


## HOST ONLY. The waving digger walks the player to its find.
func _apply_guide(peer_id: int, index: int) -> void:
	if index < 0 or index >= jobs.size() or jobs[index].is_empty():
		return
	var phase: int = jobs[index]["phase"]
	if phase != Phase.WAVE:
		return
	var list: Array[Dictionary] = jobs.duplicate(true)
	list[index]["phase"] = Phase.GUIDE
	list[index]["walk"] = _walk(camp_spot(index), work_world(index))
	_set_jobs(list)
	Net.notify_peer(peer_id, "Follow bear %d to the find. It left a block of ice around it for you to chip away." % (index + 1))


# Every column dug: run to camp from the bottom of the shaft.
func _report(index: int, next: Dictionary) -> void:
	next["phase"] = Phase.REPORT
	next["col"] = (next["plan"] as Array).size() - 1
	var plan: Array = next["plan"]
	var spot: Vector2 = plan[0]["spot"]
	var bottom_y: float = plan[0]["to"]
	var bottom: Vector3 = _terrain.to_global(Vector3(spot.x, bottom_y, spot.y))
	next["walk"] = _walk(bottom, camp_spot(index))


func _walk(from: Vector3, to: Vector3) -> Dictionary:
	var machines: MachineService = GameSession.machines
	var ladders: Array[Dictionary] = machines.ladders if machines != null else ([] as Array[Dictionary])
	var path: Dictionary = _workers.paths.find(from, to, ladders)
	return {"path": path["points"], "climbs": path["climbs"], "placed": 0, "t": 0.0}


# Finds other diggers are on.
func _claimed(index: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in jobs.size():
		if i != index and not jobs[i].is_empty():
			out.append(jobs[i]["find"])
	return out


func _set_jobs(list: Array[Dictionary]) -> void:
	_on_jobs_applied(list)
	_on_jobs_applied_remote.rpc(list)


@rpc("authority", "call_remote", "reliable")
func _on_jobs_applied_remote(list: Array) -> void:
	_on_jobs_applied(list)


## Every PC: store the jobs.
func _on_jobs_applied(list: Array) -> void:
	jobs.assign(list)
	jobs_changed.emit()
