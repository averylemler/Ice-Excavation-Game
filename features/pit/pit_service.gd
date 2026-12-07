class_name PitService
extends Node
## Owns which pit is being dug: its seed. The seed decides where every find
## is buried (PitLayout), so it is the only pit fact that is saved and sent to
## joining players; the ice itself is saved by IceService.
## A new pit = request_new_pit() -> _apply_new_pit() on the host ->
## _on_pit_applied() on every PC -> pit_started, and the level builds it.
## Must NOT build nodes (the level does) or carve ice.

## Emitted on every PC when a pit with this seed should be built. fresh =
## false when it comes from a save or a join (letters etc. are loaded, not new).
signal pit_started(seed: int, fresh: bool)

@export var config: PitConfig

## Seed of the pit being dug (0 = none yet).
var seed: int = 0
## Where each find of this pit is buried (PitLayout.place output).
var layout: Array[Dictionary] = []
## Raised mounds on the surface (PitMounds.place output), pit space.
var mounds: Array[AABB] = []


## Asks for a brand new pit (fresh ice, finds in new places). Anyone may call.
func request_new_pit() -> void:
	if Net.is_host():
		_apply_new_pit()
	else:
		_rpc_request_new_pit.rpc_id(Net.HOST_PEER_ID)


## HOST ONLY: starts a pit with an exact seed (cheat `pit_seed`, tests).
func host_start_pit(p_seed: int) -> void:
	assert(Net.is_host())
	_on_pit_applied(p_seed, true)
	_on_pit_applied_remote.rpc(p_seed)


## Name of the layer at a pit-space height.
func layer_name_at(y: float) -> String:
	return config.layers[config.layer_index_at(y)].display_name


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"seed": seed}


## Restores get_snapshot() data: rebuilds the pit if the seed differs.
func load_snapshot(data: Dictionary) -> void:
	var saved: int = data.get("seed", 0)
	if saved != 0 and saved != seed:
		_on_pit_applied(saved, false)


## Lines for the debug overlay's pit panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["seed %d, %d finds" % [seed, layout.size()]])
	for entry: Dictionary in layout:
		var def: SpecimenDefinition = entry["definition"]
		var box: AABB = entry["box"]
		var layer: int = entry["layer"]
		lines.append("  L%d %s at %s" % [layer + 1, def.id, box.position.snapped(Vector3.ONE * 0.1)])
	return lines


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_new_pit() -> void:
	if Net.is_host():
		_apply_new_pit()


## HOST ONLY. Picks a random seed for the new pit.
func _apply_new_pit() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	host_start_pit(rng.randi_range(1, 2147483646))


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_pit_applied_remote(p_seed: int) -> void:
	_on_pit_applied(p_seed, true)


## Every PC: remember the seed, work out the layout and announce it.
func _on_pit_applied(p_seed: int, fresh: bool) -> void:
	seed = p_seed
	layout = PitLayout.place(config, seed)
	mounds = PitMounds.place(config, seed)
	Log.info(&"pit", "Pit %d: %d finds" % [seed, layout.size()])
	pit_started.emit(seed, fresh)
