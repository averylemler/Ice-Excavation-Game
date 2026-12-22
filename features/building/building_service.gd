class_name BuildingService
extends Node
## Owns everything the team built around camp (Avery's Building and Decor
## category): lampposts, hole covers, bridges and decor. Host authority for
## the list of pieces {id, pos (world), yaw, open, length}, synced as a whole
## like the ladders. host_build (a filled blueprint, BuildingKinds) /
## request_remove / request_toggle -> _apply_* (host) -> _on_pieces_applied
## (every PC) -> pieces_changed.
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
	return def != null and GameSession.owns(def.upgrade)


## How many of piece `id` the team may build (lamps and bridges grow with upgrades).
func limit(id: StringName) -> int:
	var def: BuildPiece = piece(id)
	if def == null:
		return 0
	var extra: StringName = StatIds.LAMP_COUNT if def.kind == BuildPiece.Kind.LAMP else (
			StatIds.BRIDGE_COUNT if def.kind == BuildPiece.Kind.BRIDGE else &"")
	if extra == &"":
		return def.base_count
	return roundi(GameSession.stat(extra, def.base_count))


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
	return GameSession.stat(StatIds.LAMP_RADIUS, def.light_radius)


## HOST ONLY: a piece's blueprint was filled with ice (BuildingKinds). `a` =
## where it stands, `b` = a bridge's far end.
func host_build(id: StringName, a: Vector3, b: Vector3, yaw: float) -> void:
	assert(Net.is_host())
	var length: float = Vector2(b.x - a.x, b.z - a.z).length() if piece(id).kind == BuildPiece.Kind.BRIDGE else 0.0
	_broadcast(pieces + [{"id": id, "pos": a, "yaw": yaw, "open": false, "length": length}])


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
	var at: Dictionary = spot_for(id, pos, yaw) if piece(id) != null else {}
	if at.is_empty():
		return false
	host_build(id, at["a"] as Vector3, at["b"] as Vector3, yaw)
	return true


## HOST ONLY: takes everything down (cheat build_clear).
func host_clear() -> void:
	if Net.is_host():
		_broadcast([])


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


## Where piece `id` stands if you point at `pos` (world) facing `yaw`:
## {"a", "b", "yaw"} (BlueprintAim.spot), or {} if it can't stand there. A
## bridge runs from the deck's edge, from the deck spot `pos`, the way `yaw`
## faces (its +z), out to the rim. Same answer on every PC.
func spot_for(id: StringName, pos: Vector3, yaw: float) -> Dictionary:
	match piece(id).kind:
		BuildPiece.Kind.COVER:
			var local: Vector3 = _terrain.to_local(pos)
			var y: float = BuildingRules.cover_height(_terrain, local.x, local.z, local.y + 2.0, config.cover_size, config.cover_min_drop, yaw)
			if is_nan(y):
				return {}
			var over: Vector3 = _terrain.to_global(Vector3(local.x, y, local.z))
			# b: the middle of the side it opens from, so a and b say how it is turned.
			return BlueprintAim.spot(over, over + Vector3(sin(yaw), 0.0, cos(yaw)) * config.cover_size * 0.5, yaw)
		BuildPiece.Kind.BRIDGE:
			var dir: Vector2 = Vector2(sin(yaw), cos(yaw))
			var span: Dictionary = BuildingRules.bridge_span(_pit, Vector2(pos.x, pos.z), dir, config.bridge_overlap, config.bridge_max_length)
			if span.is_empty():
				return {}
			var start: Vector2 = span["start"]
			var end: Vector2 = start + dir * (span["length"] as float)
			return BlueprintAim.spot(Vector3(start.x, _pit.deck_height, start.y), Vector3(end.x, _pit.deck_height, end.y), yaw)
	return BlueprintAim.spot(pos, pos, yaw)


## World height the planks of a hole cover at `pos` would rest at, hole or not.
func cover_rest(pos: Vector3, yaw: float) -> float:
	var local: Vector3 = _terrain.to_local(pos)
	var y: float = BuildingRules.edge_heights(_terrain, local.x, local.z, local.y + 2.0, config.cover_size, yaw).max()
	return _terrain.to_global(Vector3(local.x, y, local.z)).y


## The point of the camp deck nearest to `pos` (world; bridges start on the deck).
func on_deck_nearest(pos: Vector3) -> Vector3:
	var half: Vector2 = _pit.camp_size * 0.5
	return Vector3(clampf(pos.x, -half.x, half.x), _pit.deck_height, clampf(pos.z, -half.y, half.y))


func _on_deck(world_xz: Vector2) -> bool:
	var half: Vector2 = _pit.camp_size * 0.5
	return absf(world_xz.x) <= half.x + 0.1 and absf(world_xz.y) <= half.y + 0.1


func _broadcast(list: Array) -> void:
	_on_pieces_applied(list, false)
	_on_pieces_applied_remote.rpc(list)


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
