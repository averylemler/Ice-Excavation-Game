class_name PitService
extends Node
## Owns which pit is being dug: its seed and size (Small/Standard/Large). The seed decides where every find
## is buried (PitLayout), so it is the only pit fact that is saved and sent to
## joining players; the ice itself is saved by IceService.
## A new pit = request_new_pit() -> _apply_new_pit() on the host ->
## pit_loading on every PC (the level shows its loading screen) -> a couple of
## frames later _on_pit_applied() on every PC -> pit_started, and the level
## builds it. host_start_pit() (tests, cheats) skips the wait.
## Also owns whether the giant final find in the chamber under the pit has
## been claimed: request_claim_final() -> _apply_claim_final() on the host
## (pays its bonus, records it) -> _on_final_claim_applied() on every PC.
## Which kinds of find a new pit holds favours the kinds the team has not
## collected yet ("wanted", frozen when the pit starts, see PitFindPlan), and
## its final find is the one the expedition picked (ExpeditionService); both
## are saved and sent with the seed.
## Must NOT build nodes (the level does) or carve ice.

## Emitted on every PC when a pit with this seed should be built. fresh =
## false when it comes from a save or a join (letters etc. are loaded, not new).
signal pit_started(seed: int, fresh: bool)
## Emitted on every PC just before a new pit is built, so a loading screen
## can draw before the build stalls the game for a moment.
signal pit_loading()
## Emitted on every PC when the final find is claimed (fresh = just now, not
## from a save or a join).
signal final_find_claimed(definition: SpecimenDefinition, fresh: bool)

## Frames the host waits between pit_loading and the build (lets the loading
## screen draw; not a gameplay number).
const LOADING_FRAMES: int = 2

@export var config: PitConfig

## Seed of the pit being dug (0 = none yet).
var seed: int = 0
## Size of the pit being dug (index into config.sizes), saved and synced with the seed.
var size: int = 1
## Where each find of this pit is buried (PitLayout.place output).
var layout: Array[Dictionary] = []
## Raised mounds on the surface (PitMounds.place output), pit space.
var mounds: Array[AABB] = []
## The giant find standing in the chamber under this pit (PitLayout.final_find).
var final_find: SpecimenDefinition = null
## True once someone has walked up to the final find and claimed it.
var final_claimed: bool = false
## Id of the final find the expedition picked for this pit (empty = by seed).
var final_id: StringName = &""
## Ids of the kinds not collected yet when this pit started (PitFindPlan).
var wanted: PackedStringArray = PackedStringArray()
## Bumped by every pit start, so a new pit still waiting on LOADING_FRAMES can
## tell that another pit started meanwhile and give up.
var _start_run: int = 0


func _ready() -> void:
	size = config.default_size
	config.use_size(size)


## Asks for a brand new pit (fresh ice, finds in new places). Anyone may call.
## p_size: index into config.sizes, -1 = same size as now. A co-op game is
## always config.coop_size.
func request_new_pit(p_size: int = -1) -> void:
	if Net.is_host():
		_apply_new_pit(p_size)
	else:
		_rpc_request_new_pit.rpc_id(Net.HOST_PEER_ID, p_size)


## HOST ONLY: starts a pit with an exact seed (cheat `pit_seed`, tests).
## The final find and the wanted kinds come from the expedition and the
## collection, as for any new pit.
func host_start_pit(p_seed: int, p_size: int = -1) -> void:
	assert(Net.is_host())
	var new_size: int = _allowed_size(p_size)
	var final: StringName = GameSession.expedition.host_final_for_new_pit() if GameSession.expedition != null else &""
	var want: PackedStringArray = GameSession.collection.missing_ids() if GameSession.collection != null \
			else PackedStringArray()
	_start_run += 1
	_on_pit_applied(p_seed, new_size, final, want, true)
	_on_pit_applied_remote.rpc(p_seed, new_size, final, want)


## Name of the pit's size ("Standard").
func size_name() -> String:
	return config.sizes[size].display_name if size < config.sizes.size() else "?"


## Claims the final find (the player walked up to it in the chamber). Anyone may call.
func request_claim_final() -> void:
	if Net.is_host():
		_apply_claim_final()
	else:
		_rpc_request_claim_final.rpc_id(Net.HOST_PEER_ID)


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"seed": seed, "size": size, "final_claimed": final_claimed, "final_id": String(final_id),
		"wanted": wanted}


## Restores get_snapshot() data: rebuilds the pit if the seed differs.
func load_snapshot(data: Dictionary) -> void:
	var saved: int = data.get("seed", 0)
	var saved_size: int = data.get("size", config.default_size)  # older saves: Standard
	var saved_final: StringName = StringName(str(data.get("final_id", "")))  # older saves: by seed
	var raw_wanted: Variant = data.get("wanted", PackedStringArray())
	var saved_wanted: PackedStringArray = PackedStringArray(raw_wanted as Array) if raw_wanted is Array \
			else (raw_wanted as PackedStringArray if raw_wanted is PackedStringArray else PackedStringArray())
	if saved != 0 and (saved != seed or saved_size != size or saved_final != final_id or saved_wanted != wanted):
		_on_pit_applied(saved, saved_size, saved_final, saved_wanted, false)
	var claimed: bool = data.get("final_claimed", false)
	if claimed:
		_on_final_claim_applied(false)


## Lines for the debug overlay's pit panel.
func debug_lines() -> PackedStringArray:
	var kinds: Dictionary = {}
	for entry: Dictionary in layout:
		kinds[(entry["definition"] as SpecimenDefinition).id] = true
	var lines: PackedStringArray = PackedStringArray(["seed %d, %s, %d finds, %d kinds (%d were still missing)" % [
		seed, size_name(), layout.size(), kinds.size(), wanted.size()],
		"final find: %s (%s)" % [final_find.id if final_find != null else "none",
			"claimed" if final_claimed else "not claimed"]])
	for entry: Dictionary in layout:
		var def: SpecimenDefinition = entry["definition"]
		var box: AABB = entry["box"]
		var layer: int = entry["layer"]
		lines.append("  L%d %s at %s" % [layer + 1, def.id, box.position.snapped(Vector3.ONE * 0.1)])
	return lines


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_new_pit(p_size: int) -> void:
	if Net.is_host():
		_apply_new_pit(p_size)


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_claim_final() -> void:
	if Net.is_host():
		_apply_claim_final()


## HOST ONLY. The only place the final find gets claimed: pays its bonus and
## records it in the collection, once per pit.
func _apply_claim_final() -> void:
	if final_claimed or final_find == null:
		return
	GameSession.economy.host_add_money(final_find.base_bonus, &"final_find")
	if GameSession.collection != null:
		GameSession.collection.host_collect(final_find.id)
	_on_final_claim_applied(true)
	_on_final_claim_applied_remote.rpc()


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_final_claim_applied_remote() -> void:
	_on_final_claim_applied(true)


## Every PC: the final find is claimed.
func _on_final_claim_applied(fresh: bool) -> void:
	final_claimed = true
	if final_find != null:
		final_find_claimed.emit(final_find, fresh)


## HOST ONLY. Picks a random seed for the new pit, tells everyone it is
## loading, and starts it a couple of frames later.
func _apply_new_pit(p_size: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var new_seed: int = rng.randi_range(1, 2147483646)
	_start_run += 1
	var run: int = _start_run
	pit_loading.emit()
	_on_pit_loading_remote.rpc()
	for i: int in LOADING_FRAMES:
		await get_tree().process_frame
		if not is_inside_tree() or run != _start_run:
			return  # the level closed, or another pit started meanwhile
	host_start_pit(new_seed, p_size)


## Host -> other peers: a new pit is about to be built.
@rpc("authority", "call_remote", "reliable")
func _on_pit_loading_remote() -> void:
	pit_loading.emit()


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_pit_applied_remote(p_seed: int, p_size: int, p_final: StringName, p_wanted: PackedStringArray) -> void:
	_on_pit_applied(p_seed, p_size, p_final, p_wanted, true)


# -1 = keep the current size; online games always use the co-op size.
func _allowed_size(p_size: int) -> int:
	if Net.is_online():
		return config.coop_size
	return size if p_size < 0 else p_size


## Every PC: remember the seed, size, final find and wanted kinds, work out
## the layout and announce it.
func _on_pit_applied(p_seed: int, p_size: int, p_final: StringName, p_wanted: PackedStringArray,
		fresh: bool) -> void:
	seed = p_seed
	size = clampi(p_size, 0, maxi(config.sizes.size() - 1, 0))
	final_id = p_final
	wanted = p_wanted
	config.use_size(size)
	layout = PitLayout.place(config, seed, wanted)
	mounds = PitMounds.place(config, seed)
	final_find = PitLayout.final_find(config, seed, final_id)
	final_claimed = false
	Log.info(&"pit", "Pit %d: %d finds" % [seed, layout.size()])
	pit_started.emit(seed, fresh)
