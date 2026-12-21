class_name BuildingService
extends Node
## Owns everything the team built around camp (Avery's Building and Decor
## category): lampposts, hole covers, bridges and decor. Host authority for
## the list of pieces {id, pos (world), yaw, open, length}, synced as a whole
## like the ladders. request_place / request_remove / request_toggle ->
## _apply_* (host) -> _on_pieces_applied (every PC) -> pieces_changed.
## Saved as section "building", sent to joining players with the save.
## Must NOT change money, ice or any other system's state.

## Every PC: the list of pieces changed (loaded = from a save, a join or a new pit).
signal pieces_changed(loaded: bool)

@export var config: BuildingConfig = preload("res://data/building/building_config.tres")

## Every built piece: {"id": StringName, "pos": Vector3, "yaw": float, "open": bool, "length": float}.
var pieces: Array[Dictionary] = []

var _terrain: PitTerrain = null
var _pit: PitConfig = null


## Connects to the pit. Call once from the level.
func setup(terrain: PitTerrain, pit_config: PitConfig) -> void:
	_terrain = terrain
	_pit = pit_config


## The piece definition with this id, or null.
func piece(id: StringName) -> BuildPiece:
	for def: BuildPiece in config.pieces:
		if def.id == id:
			return def
	return null


## The piece id of a built entry.
static func id_of(entry: Dictionary) -> StringName:
	var id: StringName = entry.get("id", &"")
	return id


## True if the team bought the upgrade that unlocks piece `id`.
func unlocked(id: StringName) -> bool:
	var def: BuildPiece = piece(id)
	return def != null and GameSession.upgrades != null and GameSession.upgrades.is_owned(def.upgrade)


## How many of piece `id` the team may build (lamps and bridges grow with upgrades).
func limit(id: StringName) -> int:
	var def: BuildPiece = piece(id)
	if def == null:
		return 0
	var extra: StringName = StatIds.LAMP_COUNT if def.kind == BuildPiece.Kind.LAMP else (
			StatIds.BRIDGE_COUNT if def.kind == BuildPiece.Kind.BRIDGE else &"")
	if extra == &"" or GameSession.upgrades == null:
		return def.base_count
	return roundi(GameSession.upgrades.get_stat(extra, def.base_count))


## How many of piece `id` stand now.
func count(id: StringName) -> int:
	return pieces.filter(func(p: Dictionary) -> bool: return id_of(p) == id).size()


## How far a lamppost (or another light) of piece `id` reaches, upgrades applied.
func light_radius(id: StringName) -> float:
	var def: BuildPiece = piece(id)
	if def == null or def.light_radius <= 0.0:
		return 0.0
	if def.kind != BuildPiece.Kind.LAMP or GameSession.upgrades == null:
		return def.light_radius
	return GameSession.upgrades.get_stat(StatIds.LAMP_RADIUS, def.light_radius)


## Asks to build piece `id` at `pos` (world: where you aim, or where you
## stand for a bridge) facing `yaw`. Anyone may call.
func request_place(id: StringName, pos: Vector3, yaw: float) -> void:
	if Net.is_host():
		_apply_place(Net.local_peer_id(), id, pos, yaw)
	else:
		_rpc_place.rpc_id(Net.HOST_PEER_ID, id, pos, yaw)


## Asks to take piece `index` down. Anyone may call.
func request_remove(index: int) -> void:
	if Net.is_host():
		_apply_remove(Net.local_peer_id(), index)
	else:
		_rpc_remove.rpc_id(Net.HOST_PEER_ID, index)


## Asks to flip hole cover `index` open or shut. Anyone may call.
func request_toggle(index: int) -> void:
	if Net.is_host():
		_apply_toggle(index)
	else:
		_rpc_toggle.rpc_id(Net.HOST_PEER_ID, index)


## Every PC, when a new pit is built: covers and bridges go (the holes and the
## rim changed), and so does anything that stood on the old pit's ice.
func reset_for_new_pit() -> void:
	var keep: Array[Dictionary] = []
	for p: Dictionary in pieces:
		var def: BuildPiece = piece(id_of(p))
		if def == null or def.kind == BuildPiece.Kind.COVER or def.kind == BuildPiece.Kind.BRIDGE:
			continue
		var pos: Vector3 = p["pos"]
		if _on_deck(Vector2(pos.x, pos.z)) or PitOutline.distance(_pit, pos.x + _pit.camp_center.x, pos.z + _pit.camp_center.y) > 0.0:
			keep.append(p)
	_on_pieces_applied(keep, true)


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"pieces": pieces.duplicate(true)}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var list: Array[Dictionary] = []
	for p: Variant in data.get("pieces", []):
		if p is Dictionary and piece(StringName(str((p as Dictionary).get("id", "")))) != null:
			list.append(p)
	_on_pieces_applied(list, true)


## Lines for the debug overlay's "Building" panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for def: BuildPiece in config.pieces:
		lines.append("%s: %d / %d%s" % [def.id, count(def.id), limit(def.id), "" if unlocked(def.id) else " (locked)"])
	return lines


## HOST ONLY: builds a piece without the upgrade or limit (cheats, tests).
## Returns false if it cannot stand there.
func host_place_free(id: StringName, pos: Vector3, yaw: float) -> bool:
	var entry: Dictionary = _entry_for(id, pos, yaw)
	if entry.is_empty():
		return false
	_broadcast(pieces + [entry])
	return true


## HOST ONLY: takes everything down (cheat build_clear).
func host_clear() -> void:
	if Net.is_host():
		_broadcast([])


## HOST ONLY. The only place pieces are built.
func _apply_place(peer_id: int, id: StringName, pos: Vector3, yaw: float) -> void:
	var def: BuildPiece = piece(id)
	if def == null:
		return
	if not unlocked(id):
		Net.notify_peer(peer_id, "Buy %s in the tool shop first." % def.title)
		return
	if count(id) >= limit(id):
		Net.notify_peer(peer_id, "You can build %d %s. Take one down (E) or buy more in the shop." % [limit(id), def.title.to_lower()])
		return
	var entry: Dictionary = _entry_for(id, pos, yaw)
	if entry.is_empty():
		Net.notify_peer(peer_id, _refusal(def))
		return
	_broadcast(pieces + [entry])
	Net.notify_peer(peer_id, "Built: %s" % def.title)


## HOST ONLY.
func _apply_remove(peer_id: int, index: int) -> void:
	if index < 0 or index >= pieces.size():
		return
	var list: Array[Dictionary] = pieces.duplicate()
	var def: BuildPiece = piece(id_of(list[index]))
	list.remove_at(index)
	_broadcast(list)
	Net.notify_peer(peer_id, "Took down: %s" % (def.title if def != null else "it"))


## HOST ONLY.
func _apply_toggle(index: int) -> void:
	if index < 0 or index >= pieces.size():
		return
	var def: BuildPiece = piece(id_of(pieces[index]))
	if def == null or def.kind != BuildPiece.Kind.COVER:
		return
	var list: Array[Dictionary] = pieces.duplicate(true)
	var was_open: bool = list[index]["open"]
	list[index]["open"] = not was_open
	_broadcast(list)


# The piece to add, or {} if it can't stand there.
func _entry_for(id: StringName, pos: Vector3, yaw: float) -> Dictionary:
	var def: BuildPiece = piece(id)
	if def == null:
		return {}
	var entry: Dictionary = {"id": id, "pos": pos, "yaw": yaw, "open": false, "length": 0.0}
	match def.kind:
		BuildPiece.Kind.COVER:
			var local: Vector3 = _terrain.to_local(pos)
			var y: float = BuildingRules.cover_height(_terrain, local.x, local.z, local.y + 2.0, config.cover_size, config.cover_min_drop)
			if is_nan(y):
				return {}
			entry["pos"] = _terrain.to_global(Vector3(local.x, y, local.z))
			entry["yaw"] = snappedf(yaw, PI * 0.5)
		BuildPiece.Kind.BRIDGE:
			var dir: Vector2 = Vector2(sin(yaw), cos(yaw))
			var span: Dictionary = BuildingRules.bridge_span(_pit, Vector2(pos.x, pos.z), dir, config.bridge_overlap, config.bridge_max_length)
			if span.is_empty():
				return {}
			var start: Vector2 = span["start"]
			entry["pos"] = Vector3(start.x, _pit.deck_height, start.y)
			entry["length"] = span["length"]
	return entry


func _refusal(def: BuildPiece) -> String:
	match def.kind:
		BuildPiece.Kind.COVER:
			return "Look at a hole in the ice to cover it."
		BuildPiece.Kind.BRIDGE:
			return "Stand on the camp deck, facing the pit's edge, to build a bridge."
	return "It can't stand there."


func _on_deck(world_xz: Vector2) -> bool:
	var half: Vector2 = _pit.camp_size * 0.5
	return absf(world_xz.x) <= half.x + 0.1 and absf(world_xz.y) <= half.y + 0.1


func _broadcast(list: Array) -> void:
	_on_pieces_applied(list, false)
	_on_pieces_applied_remote.rpc(list)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place(id: StringName, pos: Vector3, yaw: float) -> void:
	if Net.is_host():
		_apply_place(multiplayer.get_remote_sender_id(), id, pos, yaw)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_remove(index: int) -> void:
	if Net.is_host():
		_apply_remove(multiplayer.get_remote_sender_id(), index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_toggle(index: int) -> void:
	if Net.is_host():
		_apply_toggle(index)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_pieces_applied_remote(list: Array) -> void:
	_on_pieces_applied(list, false)


## Every PC: the new list of pieces.
func _on_pieces_applied(list: Array, loaded: bool) -> void:
	pieces.clear()
	for p: Variant in list:
		if p is Dictionary:
			pieces.append((p as Dictionary).duplicate(true))
	pieces_changed.emit(loaded)
