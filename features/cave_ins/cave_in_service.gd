class_name CaveInService
extends Node
## Cave-ins and support beams. Deep in the pit (CaveInConfig.from_depth),
## a player standing under an ice roof (a tunnel or a cave, not the open pit)
## may hear it creak. It cracks for warning_seconds: time to run, or to stand
## a support beam (upgrade, B), which stops it at once. Then the ice falls for
## fall_seconds, and anyone it caught lies buried and dies.
## Host: _process rolls the checks -> CaveInCollapse (child node) runs it.
## Beams: request_place_beam() / request_remove_beam() -> _apply_*() ->
## _on_beams_applied() (whole list). Saved as section "cave_ins" (beams),
## reset by a new pit. Must NOT change money; packs only via InventoryService.host_*.

## Every PC: the roof over `spot` (world) is creaking; it falls in warning_seconds.
signal warned(peer_id: int, spot: Vector3)
## Every PC: the roof over `spot` holds after all: a beam (`braced`) or luck.
signal settled(spot: Vector3, braced: bool)
## Every PC: the roof is coming down on `spot` for fall_seconds. `trapped`
## are the players under it: too late for them (they can only watch).
signal falling(spot: Vector3, trapped: PackedInt32Array)
## Every PC: rubble came down at `spot` (world).
signal collapsed(spot: Vector3)
## Every PC: `peer_id` was caught under the rubble and died: cause &"crushed"
## (the ice fell right on them) or &"suffocated" (buried in it). Their own
## PC ends their game (PitSiteSurvival).
signal caught(peer_id: int, cause: StringName)
## Every PC: the list of standing beams changed.
signal beams_changed()
## Every PC: a new pit; cave-ins on their way are forgotten.
signal pit_reset()

@export var config: CaveInConfig
## The Players node (host reads where everyone stands).
@export var players_root: Node

## Standing beams: {"pos": Vector3 (world, at the floor), "height": float}.
var beams: Array[Dictionary] = []
## Cheat: no cave-ins at all.
var disabled: bool = false

var _terrain: PitTerrain = null
var _wait: float = 0.0
var _collapse: CaveInCollapse = CaveInCollapse.new()
var _cooldown: Dictionary[int, float] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	assert(config != null, "CaveInService needs a CaveInConfig")
	_rng.randomize()
	_collapse.name = "Collapse"  # the same RPC path on every PC
	add_child(_collapse)
	_collapse.warned.connect(warned.emit)
	_collapse.settled.connect(settled.emit)
	_collapse.falling.connect(falling.emit)
	_collapse.collapsed.connect(collapsed.emit)
	_collapse.caught.connect(caught.emit)


## The pit's ice, for roofs and rubble. Called by the level.
func setup(terrain: PitTerrain) -> void:
	_terrain = terrain
	_collapse.setup(config, terrain, players_root, is_braced, _near_find)


## Beams the team may stand up (from upgrades; 0 = none bought).
func beam_limit() -> int:
	return roundi(GameSession.stat(StatIds.SUPPORT_BEAMS, 0.0))


## Height (m above `feet`, world) of the ice roof over it, or -1 if none
## within `max_height`. Same answer on every PC (reads the ice data).
func roof_above(feet: Vector3, max_height: float) -> float:
	return CaveInRoof.height(_terrain, feet, max_height) if _terrain != null else -1.0


## True if a standing beam holds up the roof at `spot` (world).
func is_braced(spot: Vector3) -> bool:
	for beam: Dictionary in beams:
		var at: Vector3 = beam["pos"]
		if at.distance_to(spot) <= config.beam_radius:
			return true
	return false


## True if a cave-in could start over `feet` (world): deep enough, under a
## roof, not braced, not next to a find.
func at_risk(feet: Vector3) -> bool:
	return -feet.y >= config.from_depth and roof_above(feet, config.roof_height) > 0.0 \
			and not is_braced(feet) and not _near_find(feet)


## Asks to stand a beam at `feet` (world). Anyone may call (BeamPlacer).
func request_place_beam(feet: Vector3) -> void:
	if Net.is_host():
		_apply_place_beam(Net.local_peer_id(), feet)
	else:
		_rpc_request_place_beam.rpc_id(Net.HOST_PEER_ID, feet)


## Beams the players stood up (bear beams don't count toward beam_limit).
func player_beam_count() -> int:
	var count: int = 0
	for beam: Dictionary in beams:
		if not beam.get("bear", false):
			count += 1
	return count


## HOST ONLY. A digger bear stands a beam at `feet` (world) under an ice
## roof. False if there is no roof or all max_bear_beams are up.
func host_place_bear_beam(feet: Vector3) -> bool:
	assert(Net.is_host())
	return _apply_place_bear_beam(feet)


## Asks to take a beam down (E on it). Anyone may call.
func request_remove_beam(index: int) -> void:
	if Net.is_host():
		_apply_remove_beam(index)
	else:
		_rpc_request_remove_beam.rpc_id(Net.HOST_PEER_ID, index)


## HOST ONLY (cheats, tests): starts a cave-in over `feet` (world) right away.
func host_start_cave_in(peer_id: int, feet: Vector3) -> void:
	assert(Net.is_host())
	_cooldown[peer_id] = config.cooldown_seconds
	_collapse.host_start(peer_id, feet)


## Every PC: forgets the beams (a new pit).
func reset_for_new_pit() -> void:
	beams.clear()
	_collapse.clear()
	beams_changed.emit()
	pit_reset.emit()


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"beams": beams.duplicate(true)}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var list: Array = data.get("beams", [])
	_on_beams_applied(list)


## Lines for the debug overlay's cave-in panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"beams %d / %d (+%d by bears)%s" % [player_beam_count(), beam_limit(), beams.size() - player_beam_count(), "  cave-ins OFF" if disabled else ""],
		"next check in %.1f s, cooldowns %s, cave-ins on their way %d" % [_wait, str(_cooldown), _collapse.count()],
	])


func _process(delta: float) -> void:
	if not Net.is_host() or players_root == null or _terrain == null:
		return
	_collapse.host_step(delta)
	for peer: int in _cooldown.keys():
		_cooldown[peer] -= delta
		if _cooldown[peer] <= 0.0:
			_cooldown.erase(peer)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = config.check_seconds
	if disabled:
		return
	for child: Node in players_root.get_children():
		var player: Node3D = child as Node3D
		var peer: int = str(child.name).to_int()
		if player == null or _cooldown.has(peer) or not at_risk(player.global_position):
			continue
		if _rng.randf() < config.chance_per_check * GameSession.stat(StatIds.CAVE_IN_CHANCE, 1.0):
			host_start_cave_in(peer, player.global_position)


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_place_beam(feet: Vector3) -> void:
	if Net.is_host():
		_apply_place_beam(multiplayer.get_remote_sender_id(), feet)


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_remove_beam(index: int) -> void:
	if Net.is_host():
		_apply_remove_beam(index)


## HOST ONLY. The only place beams are stood up.
func _apply_place_beam(peer_id: int, feet: Vector3) -> void:
	if beam_limit() <= 0:
		Net.notify_peer(peer_id, "You need Support Beams first (shop).")
		return
	if player_beam_count() >= beam_limit():
		Net.notify_peer(peer_id, "All %d support beams are up. Press E on one to take it down." % beam_limit())
		return
	var height: float = roof_above(feet, config.beam_max_height)
	if height < 0.0:
		Net.notify_peer(peer_id, "Stand under an ice roof (a tunnel or cave) to put up a beam.")
		return
	var list: Array = beams.duplicate(true)
	list.append({"pos": feet, "height": height})
	_set_beams(list)
	Net.notify_peer(peer_id, "Support beam up (%d / %d). No cave-ins within %.0f m." % [player_beam_count(), beam_limit(), config.beam_radius])


## HOST ONLY. The only place bear beams are stood up.
func _apply_place_bear_beam(feet: Vector3) -> bool:
	if beams.size() - player_beam_count() >= config.max_bear_beams:
		return false
	var height: float = roof_above(feet, config.beam_max_height)
	if height < 0.0:
		return false
	var list: Array = beams.duplicate(true)
	list.append({"pos": feet, "height": height, "bear": true})
	_set_beams(list)
	return true


## HOST ONLY. The only place beams are taken down.
func _apply_remove_beam(index: int) -> void:
	if index < 0 or index >= beams.size():
		return
	var list: Array = beams.duplicate(true)
	list.remove_at(index)
	_set_beams(list)


func _set_beams(list: Array) -> void:
	_on_beams_applied(list)
	_on_beams_applied_remote.rpc(list)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_beams_applied_remote(list: Array) -> void:
	_on_beams_applied(list)


## Every PC: store the beam list.
func _on_beams_applied(list: Array) -> void:
	beams.clear()
	for entry: Variant in list:
		var beam: Dictionary = entry as Dictionary
		if beam != null and beam.has("pos"):
			beams.append(beam)
	beams_changed.emit()


# Near a find's soft zone: rubble there would fill the find's hollow.
func _near_find(feet: Vector3) -> bool:
	if _terrain == null:
		return false
	var p: Vector3 = _terrain.to_local(feet)
	for box: AABB in _terrain.volume.rules.soft_boxes:
		if box.grow(config.find_clearance + config.rubble_radius).has_point(p):
			return true
	return false
