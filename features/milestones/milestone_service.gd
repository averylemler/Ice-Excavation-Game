class_name MilestoneService
extends Node
## Host authority for how deep the team has dug in this pit (the lowest ice
## any chip or machine has cut) and which depth milestones that reached.
## Upgrades with a `min_depth` can only be bought once the team dug that deep
## (UpgradeService asks depth_reached()). Host: listens to IceService ->
## _apply_depth() -> _on_depth_applied() on every PC. Saved as section
## "milestones", reset by a new pit (each pit is dug from the top again).
## Must NOT change ice, money or upgrades.

## Every PC: the depth reached changed.
signal depth_changed(depth: float)
## Every PC: milestone `index` was reached (not sent again when a save loads).
signal milestone_reached(index: int)

@export var config: MilestoneConfig

## Deepest point dug in this pit (m below the original surface). Every PC.
var depth: float = 0.0
## Milestones reached so far (count, shallowest first). Every PC.
var reached: int = 0

var _surface_y: float = 0.0
var _host_depth: float = 0.0


## Listens to the ice. surface_y = pit-space height of the original surface.
func setup(ice: IceService, surface_y: float) -> void:
	_surface_y = surface_y
	ice.carve_applied.connect(_on_carve_applied)


## Deepest point dug in this pit (m).
func depth_reached() -> float:
	return depth


## Depth of the next milestone (m), or -1 when every one is reached.
func next_depth() -> float:
	return config.depths[reached] if reached < config.depths.size() else -1.0


## Text for a milestone: "12 m: Blue Ice. Unlocks ...".
func describe(index: int) -> String:
	var title: String = config.titles[index] if index < config.titles.size() else "Milestone %d" % (index + 1)
	var unlock: String = config.unlocks[index] if index < config.unlocks.size() else ""
	return "%.0f m: %s.%s" % [config.depths[index], title, (" Unlocks " + unlock) if unlock != "" else ""]


## Every PC, when a new pit is built: nothing dug yet.
func reset_for_new_pit() -> void:
	_host_depth = 0.0
	_on_depth_applied(0.0, 0, false)


## HOST ONLY, cheat `depth_reach`: as if the team had dug `metres` deep.
func host_reach(metres: float) -> void:
	assert(Net.is_host())
	_host_depth = maxf(_host_depth, metres)
	_apply_depth()


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"depth": depth}


## Restores get_snapshot() data (no celebration).
func load_snapshot(data: Dictionary) -> void:
	var saved: float = data.get("depth", 0.0)
	_host_depth = saved
	_on_depth_applied(saved, _count_at(saved), false)


## Lines for the debug overlay's "Milestones" panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["dug %.1f m deep, %d / %d milestones" % [depth, reached, config.depths.size()]])
	for i: int in config.depths.size():
		lines.append("%s %s" % ["[x]" if i < reached else "[ ]", describe(i)])
	return lines


func _on_carve_applied(op: CarveOp, result: IceCarveResult, _by_peer: int) -> void:
	if not Net.is_host() or result.total_litres() <= 0.0:
		return
	var lowest: float = op.center.y - op.radius - op.length * 0.5
	var dug: float = _surface_y - maxf(lowest, result.area.position.y)
	if dug > _host_depth:
		_host_depth = dug
		_apply_depth()


## HOST ONLY. Sends the depth when it grew enough or reached a milestone.
func _apply_depth() -> void:
	var count: int = _count_at(_host_depth)
	if count == reached and _host_depth < depth + config.sync_step:
		return
	var celebrate: bool = count > reached
	_on_depth_applied(_host_depth, count, celebrate)
	_on_depth_applied_remote.rpc(_host_depth, count, celebrate)


func _count_at(metres: float) -> int:
	var count: int = 0
	for d: float in config.depths:
		if metres >= d:
			count += 1
	return count


@rpc("authority", "call_remote", "reliable")
func _on_depth_applied_remote(p_depth: float, count: int, celebrate: bool) -> void:
	_on_depth_applied(p_depth, count, celebrate)


## Every PC.
func _on_depth_applied(p_depth: float, count: int, celebrate: bool) -> void:
	var before: int = reached
	depth = p_depth
	reached = count
	depth_changed.emit(depth)
	if celebrate:
		for i: int in range(before, count):
			milestone_reached.emit(i)
