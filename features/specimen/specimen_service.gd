class_name SpecimenService
extends Node
## Owns each find's condition (damage) and whether it has been freed, and
## pays the "Freed!" bonus for every find in the pit. Exposure is recalculated on every PC from the ice, but
## only the host decides damage and "freed".
## The HUD shows the "focused" find: the one most recently uncovered or hit.
## `specimen`, `condition` and `freed` always describe that find.
## Must NOT carve ice or change money except via EconomyService.host_add_money.

## Exposure / condition of the FOCUSED find.
signal exposure_changed(percent: float)
signal condition_changed(percent: float)
signal specimen_freed(definition: SpecimenDefinition, condition: float, bonus: int)
## Emitted on every peer when the focused find's condition first drops to the warning level.
signal condition_low(percent: float)
## Emitted on every peer the first time any ice is cleared off a find.
signal find_discovered(definition: SpecimenDefinition)
## Emitted on every peer when the HUD should show a different find.
signal focus_changed(index: int)
## Emitted after load_snapshot() (a save or a join) restored every find.
signal states_loaded()

## All finds, in a fixed order that is the same on every PC.
var finds: Array[Specimen] = []
## Index of the focused find in `finds` (-1 = none yet).
var focus_index: int = -1
## The focused find, or null.
var specimen: Specimen:
	get:
		return finds[focus_index] if focus_index >= 0 and focus_index < finds.size() else null
## Condition of the focused find (100 if none).
var condition: float:
	get:
		return _condition[focus_index] if specimen != null else 100.0
## True if the focused find is freed.
var freed: bool:
	get:
		return _freed[focus_index] == 1 if specimen != null else false

var _condition: PackedFloat32Array = PackedFloat32Array()
var _freed: PackedByteArray = PackedByteArray()
var _discovered: PackedByteArray = PackedByteArray()
var _terrain: IceTerrain = null


## Connects to the ice. Called once by the level.
func setup(ice: IceService) -> void:
	ice.carve_applied.connect(_on_ice_carve_applied)
	_terrain = ice.block


## Replaces all finds; each starts at full condition, buried. Called on EVERY
## peer when a level or pit is built (that itself is networked), so this
## local reset is the same everywhere. The first find is focused when there
## is only one; with several, nothing is focused until one is uncovered.
func set_specimens(list: Array[Specimen]) -> void:
	finds = list
	_condition.resize(finds.size())
	_condition.fill(100.0)
	_freed.resize(finds.size())
	_freed.fill(0)
	_discovered.resize(finds.size())
	_discovered.fill(0)
	focus_index = 0 if finds.size() == 1 else -1
	focus_changed.emit(focus_index)
	condition_changed.emit(condition)


## Condition (0..100) of find `index`.
func condition_of(index: int) -> float:
	return _condition[index]


## True if find `index` is freed.
func is_freed(index: int) -> bool:
	return _freed[index] == 1


## True once any ice has been cleared off find `index`.
func is_discovered(index: int) -> bool:
	return _discovered[index] == 1


## Number of finds freed so far.
func freed_count() -> int:
	return _freed.count(1)


## True when the focused find's condition is at or below its warning level.
func is_condition_low() -> bool:
	return specimen != null and condition <= specimen.definition.low_condition_warning_percent


## Fraction of the focused find uncovered, 0..100.
func get_exposure_percent() -> float:
	return specimen.get_exposure() * 100.0 if specimen != null else 0.0


## Recounts every sample point of every find (after load or reset).
func recheck_all(terrain: IceTerrain) -> void:
	for i: int in finds.size():
		finds[i].update_exposure(terrain, null)
		if finds[i].get_exposure() > 0.0:
			_discovered[i] = 1
	exposure_changed.emit(get_exposure_percent())


## Save / late-join data. "finds" has every find; "condition"/"freed" repeat
## the first find's (kept so the save format stays the same).
func get_snapshot() -> Dictionary:
	var list: Array = []
	for i: int in finds.size():
		list.append({"condition": _condition[i], "freed": _freed[i] == 1})
	var first: Dictionary = list[0] if not list.is_empty() else {"condition": 100.0, "freed": false}
	return {"condition": first["condition"], "freed": first["freed"], "finds": list, "focus": focus_index}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var list: Array = data.get("finds", [{"condition": data.get("condition", 100.0), "freed": data.get("freed", false)}])
	for i: int in mini(list.size(), finds.size()):
		var entry: Dictionary = list[i]
		var c: float = entry.get("condition", 100.0)
		var f: bool = entry.get("freed", false)
		_on_state_applied(i, c, f, -1)  # -1 = loaded, no celebration
	var focus: int = data.get("focus", focus_index)
	_set_focus(focus if focus < finds.size() else -1)
	states_loaded.emit()


## Lines for the debug overlay's specimen panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for i: int in finds.size():
		var def: SpecimenDefinition = finds[i].definition
		lines.append("%s%s exposure %.1f %% (freed at %.0f %%) condition %.1f %% freed %s" % [
			"> " if i == focus_index else "  ", def.display_name, finds[i].get_exposure() * 100.0,
			def.freed_threshold * 100.0, _condition[i], _freed[i] == 1])
	return lines


func _on_ice_carve_applied(op: CarveOp, result: IceCarveResult, by_peer: int) -> void:
	for i: int in finds.size():
		var find: Specimen = finds[i]
		if not find.bounds().intersects(result.area):
			continue
		if find.update_exposure(_terrain, result.area):
			if _discovered[i] == 0 and find.get_exposure() > 0.0:
				_discovered[i] = 1
				find_discovered.emit(find.definition)
			_set_focus(i)
			exposure_changed.emit(get_exposure_percent())
		if Net.is_host():
			_apply_hit(i, op, by_peer)


## Makes find `index` the one the HUD shows (cheat pit_goto_find). Only this
## PC's view; no game state changes.
func focus_on(index: int) -> void:
	if index >= 0 and index < finds.size():
		_set_focus(index)


func _set_focus(index: int) -> void:
	if index == focus_index:
		return
	focus_index = index
	focus_changed.emit(focus_index)
	exposure_changed.emit(get_exposure_percent())
	condition_changed.emit(condition)


## HOST ONLY. The only place condition and "freed" change during play.
func _apply_hit(index: int, op: CarveOp, by_peer: int) -> void:
	if _freed[index] == 1:
		return
	var find: Specimen = finds[index]
	var def: SpecimenDefinition = find.definition
	var old_condition: float = _condition[index]
	var new_condition: float = old_condition
	var depth: float = find.penetration(op) if op.impact > 0.0 else 0.0  # the mining laser has no impact
	if depth > 0.0:
		new_condition = maxf(0.0, old_condition - def.damage_per_hit * op.impact * depth)
		Net.notify_peer(by_peer, "Careful! You hit the %s." % def.display_name.to_lower())
		var warn_at: float = def.low_condition_warning_percent
		if old_condition > warn_at and new_condition <= warn_at:
			for peer: int in Net.get_peers():
				Net.notify_peer(peer, "WARNING: the %s is badly damaged (%.0f %%)! Use gentle hits." % [
					def.display_name.to_lower(), new_condition])
	if find.get_exposure() >= def.freed_threshold:
		var bonus: int = roundi(def.base_bonus * new_condition / 100.0 * _find_bonus())
		GameSession.economy.host_add_money(bonus, &"specimen_bonus")
		_set_state(index, new_condition, true, bonus)
		Log.info(&"specimen", "%s freed at %.1f %% condition, bonus $%d" % [def.id, new_condition, bonus])
	elif new_condition != old_condition:
		_set_state(index, new_condition, false, 0)


func _set_state(index: int, new_condition: float, new_freed: bool, bonus: int) -> void:
	_on_state_applied(index, new_condition, new_freed, bonus)
	_on_state_applied_remote.rpc(index, new_condition, new_freed, bonus)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_state_applied_remote(index: int, new_condition: float, new_freed: bool, bonus: int) -> void:
	_on_state_applied(index, new_condition, new_freed, bonus)


## Every peer: store and announce. bonus -1 = loaded from a save (no celebration).
func _on_state_applied(index: int, new_condition: float, new_freed: bool, bonus: int) -> void:
	if index < 0 or index >= finds.size():
		return
	if bonus >= 0:
		_set_focus(index)
	var def: SpecimenDefinition = finds[index].definition
	var just_freed: bool = new_freed and _freed[index] == 0
	var was_low: bool = _condition[index] <= def.low_condition_warning_percent
	_condition[index] = new_condition
	_freed[index] = 1 if new_freed else 0
	if index == focus_index:
		if new_condition <= def.low_condition_warning_percent and not was_low and bonus >= 0:
			condition_low.emit(new_condition)
		condition_changed.emit(condition)
	if just_freed and bonus >= 0:
		specimen_freed.emit(def, new_condition, bonus)


# Museum upgrades: the owl pays more for every find (StatIds.FIND_BONUS).
func _find_bonus() -> float:
	return GameSession.upgrades.get_stat(StatIds.FIND_BONUS, 1.0) if GameSession.upgrades != null else 1.0
