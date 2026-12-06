class_name SpecimenService
extends Node
## Owns the specimen's condition (damage) and whether it has been freed, and
## pays the "Freed!" bonus. Exposure is recalculated on every PC from the ice,
## but only the host decides damage and "freed".
## Must NOT carve ice or change money except via EconomyService.host_add_money.

signal exposure_changed(percent: float)
signal condition_changed(percent: float)
signal specimen_freed(definition: SpecimenDefinition, condition: float, bonus: int)

var specimen: Specimen = null
var condition: float = 100.0
var freed: bool = false


## Connects to the ice and the specimen node. Called by the level.
func setup(p_specimen: Specimen, ice: IceService) -> void:
	specimen = p_specimen
	ice.carve_applied.connect(_on_ice_carve_applied)


## Fraction uncovered, 0..100.
func get_exposure_percent() -> float:
	return specimen.get_exposure() * 100.0 if specimen != null else 0.0


## Recounts every sample point (after load or reset).
func recheck_all(volume: IceVolume) -> void:
	specimen.update_exposure(volume, Vector3.ZERO, INF)
	exposure_changed.emit(get_exposure_percent())


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"condition": condition, "freed": freed}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var c: float = data.get("condition", 100.0)
	var f: bool = data.get("freed", false)
	_on_state_applied(c, f, -1)  # -1 = loaded, no celebration


## HOST ONLY: resets condition for a fresh block (cheat ice_reset / new dig).
func host_reset() -> void:
	_set_state(100.0, false, 0)


## Lines for the debug overlay's specimen panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"%s exposure %.1f %% (freed at %.0f %%)" % [specimen.definition.display_name, get_exposure_percent(),
			specimen.definition.freed_threshold * 100.0],
		"condition %.1f %%  freed: %s" % [condition, freed],
	])


func _on_ice_carve_applied(op: CarveOp, _litres: float, by_peer: int) -> void:
	var reach: float = op.radius * (1.0 + op.roughness)
	if specimen.update_exposure(GameSession.ice.block.volume, op.center, reach):
		exposure_changed.emit(get_exposure_percent())
	if Net.is_host():
		_apply_hit(op, by_peer)


## HOST ONLY. The only place condition and "freed" change during play.
func _apply_hit(op: CarveOp, by_peer: int) -> void:
	if freed:
		return
	var new_condition: float = condition
	var depth: float = specimen.penetration(op)
	if depth > 0.0:
		new_condition = maxf(0.0, condition - specimen.definition.damage_per_hit * op.impact * depth)
		Net.notify_peer(by_peer, "Careful! You hit the %s." % specimen.definition.display_name.to_lower())
	if specimen.get_exposure() >= specimen.definition.freed_threshold:
		var bonus: int = roundi(specimen.definition.base_bonus * new_condition / 100.0)
		GameSession.economy.host_add_money(bonus, &"specimen_bonus")
		_set_state(new_condition, true, bonus)
		Log.info(&"specimen", "Freed at %.1f %% condition, bonus $%d" % [new_condition, bonus])
	elif new_condition != condition:
		_set_state(new_condition, false, 0)


func _set_state(new_condition: float, new_freed: bool, bonus: int) -> void:
	_on_state_applied(new_condition, new_freed, bonus)
	_on_state_applied_remote.rpc(new_condition, new_freed, bonus)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_state_applied_remote(new_condition: float, new_freed: bool, bonus: int) -> void:
	_on_state_applied(new_condition, new_freed, bonus)


## Every peer: store and announce.
func _on_state_applied(new_condition: float, new_freed: bool, bonus: int) -> void:
	var just_freed: bool = new_freed and not freed
	condition = new_condition
	freed = new_freed
	condition_changed.emit(condition)
	if just_freed and bonus >= 0:
		specimen_freed.emit(specimen.definition, condition, bonus)
