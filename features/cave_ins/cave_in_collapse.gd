class_name CaveInCollapse
extends Node
## Runs the cave-ins on their way, for CaveInService (its child node; the
## service passes the signals on). Host: host_start() -> _apply_warning() ->
## host_step() counts each CaveIn down -> _apply_settle() when a beam holds
## the roof, or _apply_fall() -> _apply_collapse() (the rubble is the same ice
## everywhere) -> _apply_caught(); each with its _on_*_applied() on every PC.
## Must NOT change money; packs only via InventoryService.host_*.

## See the signals of the same names on CaveInService.
signal warned(peer_id: int, spot: Vector3)
signal settled(spot: Vector3, braced: bool)
signal falling(spot: Vector3, trapped: PackedInt32Array)
signal collapsed(spot: Vector3)
signal caught(peer_id: int, cause: StringName)

var _config: CaveInConfig = null
var _terrain: PitTerrain = null
var _players_root: Node = null
var _is_braced: Callable
var _near_find: Callable
var _cave_ins: Array[CaveIn] = []


## `is_braced` and `near_find`: Callables that say if a beam or a find keeps
## the ice up at a spot (world).
func setup(config: CaveInConfig, terrain: PitTerrain, players_root: Node, is_braced: Callable, near_find: Callable) -> void:
	_config = config
	_terrain = terrain
	_players_root = players_root
	_is_braced = is_braced
	_near_find = near_find


## HOST ONLY. The roof over `feet` (world) starts to go.
func host_start(peer_id: int, feet: Vector3) -> void:
	assert(Net.is_host())
	_apply_warning(peer_id, feet)


## Forgets every cave-in on its way (a new pit).
func clear() -> void:
	_cave_ins.clear()


## Cave-ins on their way (debug).
func count() -> int:
	return _cave_ins.size()


## HOST ONLY. The roof over `feet` starts to go; it falls warning_seconds later.
func _apply_warning(peer_id: int, feet: Vector3) -> void:
	_cave_ins.append(CaveIn.new(feet, _config.warning_seconds))
	_on_warning_applied(peer_id, feet)
	_on_warning_applied_remote.rpc(peer_id, feet)


## HOST ONLY, every frame. Counts every cave-in down and moves it on. Stops
## with the game (a paused game can't bury you).
func host_step(delta: float) -> void:
	for cave_in: CaveIn in _cave_ins.duplicate():
		cave_in.left -= delta
		var creaking: bool = cave_in.phase == CaveIn.Phase.WARNING
		if creaking and _is_braced.call(cave_in.spot):
			_apply_settle(cave_in, true)
		elif cave_in.left > 0.0:
			continue
		elif creaking and _near_find.call(cave_in.spot):
			_apply_settle(cave_in, false)
		elif creaking:
			_apply_fall(cave_in)
		elif cave_in.phase == CaveIn.Phase.FALLING:
			_apply_collapse(cave_in)
		else:
			_apply_caught(cave_in)


## HOST ONLY. The roof holds: nothing falls.
func _apply_settle(cave_in: CaveIn, braced: bool) -> void:
	_cave_ins.erase(cave_in)
	_on_settled_applied(cave_in.spot, braced)
	_on_settled_applied_remote.rpc(cave_in.spot, braced)


## HOST ONLY. The ice comes down. Whoever is under it now is caught.
func _apply_fall(cave_in: CaveIn) -> void:
	cave_in.enter(CaveIn.Phase.FALLING, _config.fall_seconds)
	for child: Node in _players_root.get_children():
		var player: Node3D = child as Node3D
		if player == null or player.global_position.distance_to(cave_in.spot) > _config.rubble_radius:
			continue
		cave_in.trapped[str(child.name).to_int()] = &"crushed" \
				if player.global_position.distance_to(cave_in.spot) <= _config.crush_radius else &"suffocated"
	var peers: PackedInt32Array = PackedInt32Array(cave_in.trapped.keys())
	_on_fall_applied(cave_in.spot, peers)
	_on_fall_applied_remote.rpc(cave_in.spot, peers)


## HOST ONLY. The fallen ice becomes rubble that fills the spot.
func _apply_collapse(cave_in: CaveIn) -> void:
	cave_in.enter(CaveIn.Phase.BURIED, _config.buried_seconds)
	_on_collapse_applied(cave_in.spot)
	_on_collapse_applied_remote.rpc(cave_in.spot)


## HOST ONLY. The players under the rubble lose ice and die.
func _apply_caught(cave_in: CaveIn) -> void:
	_cave_ins.erase(cave_in)
	for peer: int in cave_in.trapped:
		if not _players_root.has_node(str(peer)):
			continue  # left the game meanwhile
		var inventory: InventoryService = GameSession.inventory
		var lost: float = inventory.get_litres(peer) * _config.pack_lost
		if lost > 0.0:
			inventory.host_remove_ice(peer, lost)
			if Net.is_online():  # alone, the game is over anyway
				Net.notify_peer(peer, "The cave-in buried %s of your ice." % IceWeight.tag(lost))
		_on_caught_applied(peer, cave_in.trapped[peer])
		_on_caught_applied_remote.rpc(peer, cave_in.trapped[peer])


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_warning_applied_remote(peer_id: int, feet: Vector3) -> void:
	_on_warning_applied(peer_id, feet)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_settled_applied_remote(spot: Vector3, braced: bool) -> void:
	_on_settled_applied(spot, braced)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_fall_applied_remote(spot: Vector3, trapped: PackedInt32Array) -> void:
	_on_fall_applied(spot, trapped)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_collapse_applied_remote(feet: Vector3) -> void:
	_on_collapse_applied(feet)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_caught_applied_remote(peer_id: int, cause: StringName) -> void:
	_on_caught_applied(peer_id, cause)


## Every PC: the roof creaks.
func _on_warning_applied(peer_id: int, feet: Vector3) -> void:
	warned.emit(peer_id, feet)


## Every PC: the roof holds after all.
func _on_settled_applied(spot: Vector3, braced: bool) -> void:
	settled.emit(spot, braced)


## Every PC: the ice is coming down.
func _on_fall_applied(spot: Vector3, trapped: PackedInt32Array) -> void:
	falling.emit(spot, trapped)


## Every PC: the same rubble ice fills the spot.
func _on_collapse_applied(feet: Vector3) -> void:
	if _terrain != null:
		var centre: Vector3 = _terrain.to_local(feet + Vector3.UP * _config.rubble_radius * 0.8)
		var r: float = _config.rubble_radius
		_terrain.fill_shape(AABB(centre - Vector3.ONE * r, Vector3.ONE * r * 2.0),
				func(p: Vector3) -> float: return p.distance_to(centre) - r)
	collapsed.emit(feet)


## Every PC: someone was caught and died (their own PC ends their game).
func _on_caught_applied(peer_id: int, cause: StringName) -> void:
	caught.emit(peer_id, cause)
