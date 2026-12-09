class_name ExpeditionService
extends Node
## Which expedition the team is on (Avery: after you claim a pit's giant
## final find, a new expedition starts in a new location with a different
## final find; the museum, Bearville, money and tools carry over).
## Owns the expedition number, the site (ExpeditionConfig.sites, in order),
## the giant final find picked for it, and the list of past expeditions.
## Next expedition = request_next_expedition() -> _apply_next_expedition() on
## the host (only once this pit's final find is claimed) ->
## _on_expedition_applied() on every PC -> expedition_started; then the host
## asks PitService for a new pit, which takes host_final_for_new_pit().
## Saved as section "expedition", sent to joining players.
## Must NOT build nodes or start pits itself except through PitService.

## Emitted on every PC when an expedition begins (fresh = just now, not from
## a save or a join).
signal expedition_started(number: int, site: ExpeditionSite, fresh: bool)

@export var config: ExpeditionConfig

## 1 = the first expedition.
var number: int = 1
## Id of the giant final find this expedition goes after (empty = not picked yet).
var final_id: StringName = &""
## Past expeditions, oldest first: {"number": int, "site": String, "final":
## String, "ended": int (unix seconds)}.
var history: Array[Dictionary] = []


func _ready() -> void:
	assert(config != null and not config.sites.is_empty(), "ExpeditionService needs an ExpeditionConfig with sites")


## The site of the current expedition.
func site() -> ExpeditionSite:
	return site_for(number)


## The site of expedition `n` (sites repeat after the last one).
func site_for(n: int) -> ExpeditionSite:
	return config.sites[(maxi(n, 1) - 1) % config.sites.size()]


## True once this pit's giant final find is claimed (the next expedition can start).
func can_start_next() -> bool:
	return GameSession.pit != null and GameSession.pit.final_claimed


## Asks for the next expedition (new site, new giant find, new pit). Anyone
## may call; the host refuses until the final find is claimed.
## p_size: index into PitConfig.sizes, -1 = same size as now.
func request_next_expedition(p_size: int = -1) -> void:
	if Net.is_host():
		_apply_next_expedition(p_size, false)
	else:
		_rpc_request_next.rpc_id(Net.HOST_PEER_ID, p_size)


## HOST ONLY: starts the next expedition even if the final find is not
## claimed (cheat `expedition_next`, tests).
func host_force_next(p_size: int = -1) -> void:
	assert(Net.is_host())
	_apply_next_expedition(p_size, true)


## HOST ONLY, called by PitService for every new pit: the giant final find
## of this expedition, picked the first time it is asked for. Restarting the
## pit in the same expedition keeps the same giant find.
func host_final_for_new_pit() -> StringName:
	assert(Net.is_host())
	if final_id == &"":
		final_id = _pick_final(&"")
	return final_id


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"number": number, "final_id": String(final_id), "history": history.duplicate(true)}


## Restores get_snapshot() data. Older saves have no section: expedition 1.
func load_snapshot(data: Dictionary) -> void:
	var saved_number: int = data.get("number", 1)
	_on_expedition_applied(saved_number, StringName(str(data.get("final_id", ""))),
			_typed(data.get("history", [])), false)


## Lines for the debug overlay's expedition panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray([
		"expedition %d at %s, giant find %s (%s)" % [number, site().display_name,
			final_id if final_id != &"" else "not picked",
			"claimed" if can_start_next() else "not claimed"]])
	for entry: Dictionary in history:
		lines.append("  #%d %s: %s" % [entry.get("number", 0), entry.get("site", "?"), entry.get("final", "?")])
	return lines


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_next(p_size: int) -> void:
	if Net.is_host():
		_apply_next_expedition(p_size, false)


## HOST ONLY. The only place the expedition changes: records the one that
## ended, moves to the next site, picks a different giant find, then starts
## a new pit (the collection and Bearville are untouched).
func _apply_next_expedition(p_size: int, forced: bool) -> void:
	if not forced and not can_start_next():
		return
	var ended: StringName = GameSession.pit.final_find.id if GameSession.pit.final_find != null else final_id
	var new_history: Array[Dictionary] = history.duplicate(true)
	new_history.append({"number": number, "site": String(site().id), "final": String(ended),
		"ended": int(Time.get_unix_time_from_system())})
	var next_final: StringName = _pick_final(ended)
	_on_expedition_applied(number + 1, next_final, new_history, true)
	_on_expedition_applied_remote.rpc(number, next_final, new_history)
	GameSession.pit.request_new_pit(p_size)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_expedition_applied_remote(p_number: int, p_final: StringName, p_history: Array) -> void:
	_on_expedition_applied(p_number, p_final, _typed(p_history), true)


## Every PC: store and announce.
func _on_expedition_applied(p_number: int, p_final: StringName, p_history: Array[Dictionary], fresh: bool) -> void:
	number = maxi(p_number, 1)
	final_id = p_final
	history = p_history
	Log.info(&"expedition", "Expedition %d at %s (giant find %s)" % [number, site().display_name, final_id])
	expedition_started.emit(number, site(), fresh)


# History entries from a save or the network, as a typed list.
static func _typed(list: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if list is Array:
		for entry: Variant in list:
			if entry is Dictionary:
				out.append(entry)
	return out


# A giant final find for the next pit: one the team has not found yet if any
# (never the one just claimed), else any other one. Random on the host.
func _pick_final(previous: StringName) -> StringName:
	var finals: Array[SpecimenDefinition] = GameSession.pit.config.final_finds
	var fresh: Array[StringName] = []
	var others: Array[StringName] = []
	for def: SpecimenDefinition in finals:
		if def.id == previous:
			continue
		var found: bool = GameSession.collection != null and GameSession.collection.has_found(def.id)
		if found:
			others.append(def.id)
		else:
			fresh.append(def.id)
	var pool: Array[StringName] = fresh if not fresh.is_empty() else others
	if pool.is_empty():
		return previous
	return pool[randi_range(0, pool.size() - 1)]
