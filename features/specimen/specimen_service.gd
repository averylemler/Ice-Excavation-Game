class_name SpecimenService
extends Node
## Owns the specimen's condition (damage) and whether it has been freed, and
## pays the "Freed!" bonus. Exposure is recalculated on every PC from the ice,
## but only the host decides damage and "freed".
## Must NOT carve ice or change money except via EconomyService.host_add_money.

signal exposure_changed(percent: float)
signal condition_changed(percent: float)
signal specimen_freed(definition: SpecimenDefinition, condition: float, bonus: int)
## Emitted on every peer when condition first drops to the warning level.
signal condition_low(percent: float)

var specimen: Specimen = null
var condition: float = 100.0
var freed: bool = false


## Connects to the ice. Called once by the level.
func setup(ice: IceService) -> void:
	ice.carve_applied.connect(_on_ice_carve_applied)


## Switches to a new specimen with full condition. Called on EVERY peer by the
## level when a level starts (the level start itself is networked), so this
## local reset is the same everywhere.
func set_specimen(p_specimen: Specimen) -> void:
	specimen = p_specimen
	condition = 100.0
	freed = false
	condition_changed.emit(condition)


## True when condition is at or below the definition's warning level.
func is_condition_low() -> bool:
	return specimen != null and condition <= specimen.definition.low_condition_warning_percent


## Fraction uncovered, 0..100.
func get_exposure_percent() -> float:
	return specimen.get_exposure() * 100.0 if specimen != null else 0.0


## Recounts every sample point (after load or reset).
func recheck_all(volume: IceVolume) -> void:
	specimen.update_exposure(volume, null)
	exposure_changed.emit(get_exposure_percent())


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"condition": condition, "freed": freed}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var c: float = data.get("condition", 100.0)
	var f: bool = data.get("freed", false)
	_on_state_applied(c, f, -1)  # -1 = loaded, no celebration


## Lines for the debug overlay's specimen panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"%s exposure %.1f %% (freed at %.0f %%)" % [specimen.definition.display_name, get_exposure_percent(),
			specimen.definition.freed_threshold * 100.0],
		"condition %.1f %%  freed: %s" % [condition, freed],
	])


func _on_ice_carve_applied(op: CarveOp, result: IceCarveResult, by_peer: int) -> void:
	var volume: IceVolume = GameSession.ice.block.volume
	var lo: Vector3 = volume.point_position(result.min_point.x, result.min_point.y, result.min_point.z)
	var hi: Vector3 = volume.point_position(result.max_point.x, result.max_point.y, result.max_point.z)
	var area: AABB = AABB(lo, hi - lo).grow(volume.cell_size)
	if specimen.update_exposure(volume, area):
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
		var warn_at: float = specimen.definition.low_condition_warning_percent
		if condition > warn_at and new_condition <= warn_at:
			for peer: int in Net.get_peers():
				Net.notify_peer(peer, "WARNING: the %s is badly damaged (%.0f %%)! Use gentle hits." % [
					specimen.definition.display_name.to_lower(), new_condition])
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
	var was_low: bool = is_condition_low()
	condition = new_condition
	if is_condition_low() and not was_low and bonus >= 0:
		condition_low.emit(condition)
	freed = new_freed
	condition_changed.emit(condition)
	if just_freed and bonus >= 0:
		specimen_freed.emit(specimen.definition, condition, bonus)
