class_name UpgradeLooks
extends Node
## Shows the props upgrades add to the world (UpgradeLooksConfig): each look
## appears at its anchor while the team owns its upgrade. Listens to
## UpgradeService.stats_changed, which also fires when a save or a join loads
## the owned upgrades, so upgrades bought before this feature show up too.
## Looks that belong to one system's own models (the museum's glass cases,
## robot floodlights) are done by that system; this is for props.
## READ-ONLY view: changes no game state.

@export var config: UpgradeLooksConfig = preload("res://data/upgrade_looks/upgrade_looks.tres")

var _upgrades: UpgradeService = null
var _anchors: Dictionary[StringName, Node3D] = {}
## Look index -> its prop, while shown.
var _shown: Dictionary[int, Node3D] = {}


## Follows the team's upgrades. Call once from the level.
func bind(upgrades: UpgradeService) -> void:
	name = "UpgradeLooks"
	_upgrades = upgrades
	upgrades.stats_changed.connect(refresh)


## Registers a place looks can stand (call down from the level). Looks at an
## anchor that is not registered are simply not shown.
func add_anchor(id: StringName, node: Node3D) -> void:
	_anchors[id] = node
	refresh()


## Shows or hides every look to match what the team owns.
func refresh() -> void:
	if _upgrades == null:
		return
	for i: int in config.looks.size():
		var look: UpgradeLook = config.looks[i]
		var anchor: Node3D = _anchors.get(look.anchor, null)
		var want: bool = anchor != null and is_instance_valid(anchor) and _upgrades.is_owned(look.upgrade)
		var prop: Node3D = _shown.get(i, null)
		if want and (prop == null or not is_instance_valid(prop)):
			prop = PropKit.build(look.prop)
			prop.position = look.offset
			prop.rotation.y = deg_to_rad(look.yaw_degrees)
			prop.scale = Vector3.ONE * look.scale
			anchor.add_child(prop)
			_shown[i] = prop
		elif not want and prop != null:
			if is_instance_valid(prop):
				prop.queue_free()
			_shown.erase(i)


## Ground every look at `anchor` takes up, owned or not: x, z (m, in the
## anchor's space) and radius, for whoever puts other things there.
func footprints(anchor: StringName) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for look: UpgradeLook in config.looks:
		if look.anchor == anchor:
			out.append(Vector3(look.offset.x, look.offset.z, look.radius))
	return out


## How many looks are showing (tests, debug).
func shown_count() -> int:
	return _shown.size()


## Lines for the debug overlay's "Upgrade looks" panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = ["showing %d of %d looks; anchors: %s" % [_shown.size(), config.looks.size(),
			", ".join(PackedStringArray(_anchors.keys()))]]
	for i: int in _shown:
		lines.append("  %s -> %s at %s" % [config.looks[i].upgrade, config.looks[i].prop, config.looks[i].anchor])
	return lines
