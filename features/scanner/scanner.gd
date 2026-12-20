class_name Scanner
extends Node3D
## The find scanner (Avery's idea): press R and buried finds near you glow
## through the ice for a few seconds. Bought in the shop in three levels
## (range 8 m, 16 m, the whole pit). Purely what this player sees: it changes
## no game state, so nothing is sent over the network. Ownership is the team's
## upgrades (UpgradeService). Finds come from SpecimenService.
## Must NOT change ice, finds or money.

## A scan happened (the HUD shows it). count = finds lit up; range_m = how far it saw.
signal scanned(count: int, range_m: float)
## R pressed but there is no scanner yet, or it is still recharging.
signal scan_refused(reason: String)

const GLOW_SHADER: Shader = preload("res://features/scanner/scanner_glow.gdshader")

@export var config: ScannerConfig

## The local player (set by the level); scans are centred on them.
var player: Node3D = null
## Numbers for the debug overlay.
var last_count: int = 0
var scans: int = 0

var _upgrades: UpgradeService = null
var _specimens: SpecimenService = null
var _material: ShaderMaterial = ShaderMaterial.new()
var _glow_left: float = 0.0
var _cooldown_left: float = 0.0


## Wires the services the scanner reads.
func setup(upgrades: UpgradeService, specimens: SpecimenService) -> void:
	_upgrades = upgrades
	_specimens = specimens
	_material.shader = GLOW_SHADER
	_material.render_priority = Material.RENDER_PRIORITY_MAX  # after the see-through ice, so it isn't tinted over
	_material.set_shader_parameter("glow_color", config.glow_color)


## Range in metres of the best scanner the team owns, or 0 without one.
func current_range() -> float:
	var best: float = 0.0
	for i: int in config.upgrades.size():
		if _upgrades != null and _upgrades.is_owned(config.upgrades[i]) and i < config.ranges.size():
			best = maxf(best, config.ranges[i])
	return best


## Seconds until the scanner can be used again.
func cooldown_left() -> float:
	return _cooldown_left


## Scans around the player: lights up every buried find within range.
## `ignore_rules` skips ownership and cooldown (the `scan` cheat).
func scan(ignore_rules: bool = false) -> void:
	var range_m: float = current_range()
	if ignore_rules:
		range_m = maxf(range_m, config.ranges[config.ranges.size() - 1])
	elif range_m <= 0.0:
		scan_refused.emit("You need a Find Scanner (shop) to scan for finds.")
		return
	elif _cooldown_left > 0.0:
		scan_refused.emit("Scanner recharging (%.0f s)" % ceilf(_cooldown_left))
		return
	if player == null or _specimens == null:
		return
	_clear_glow()
	var count: int = 0
	for i: int in _specimens.finds.size():
		var find: Specimen = _specimens.finds[i]
		if _specimens.is_freed(i):
			continue
		var ice_space: Node3D = find.get_parent() as Node3D  # bounds() is in the ice's space
		var center: Vector3 = ice_space.to_global(find.bounds().get_center())
		if center.distance_to(player.global_position) > range_m:
			continue
		_add_glow(find)
		count += 1
	_glow_left = config.glow_seconds * _stat(StatIds.SCANNER_GLOW)
	_cooldown_left = config.cooldown_seconds * _stat(StatIds.SCANNER_COOLDOWN)
	last_count = count
	scans += 1
	scanned.emit(count, range_m)


## Lines for the debug overlay's scanner panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"range %.0f m (owned levels: %s)" % [current_range(), ", ".join(config.upgrades.filter(
				func(id: StringName) -> bool: return _upgrades != null and _upgrades.is_owned(id)))],
		"scans %d, last lit %d finds, glowing %.1f s, recharge %.1f s" % [scans, last_count, _glow_left, _cooldown_left],
	])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.SCAN) and player != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		scan()


func _process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if _glow_left <= 0.0:
		return
	_glow_left = maxf(0.0, _glow_left - delta)
	# Full brightness, then fade out over the last 40 %.
	_material.set_shader_parameter("strength", clampf(_glow_left / (config.glow_seconds * 0.4), 0.0, 1.0))
	if _glow_left <= 0.0:
		_clear_glow()


# A glowing copy of each visible mesh of the find (the hidden gameplay
# stand-ins in ShapeParts are skipped).
func _add_glow(find: Specimen) -> void:
	for node: Node in find.find_children("*", "MeshInstance3D", true, false):
		var mesh_node: MeshInstance3D = node as MeshInstance3D
		if mesh_node.mesh == null or not mesh_node.is_visible_in_tree():
			continue
		var copy: MeshInstance3D = MeshInstance3D.new()
		copy.mesh = mesh_node.mesh
		copy.material_override = _material
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(copy)
		copy.global_transform = mesh_node.global_transform


func _clear_glow() -> void:
	for child: Node in get_children():
		child.queue_free()


# An upgrade multiplier (1 with no upgrades service).
func _stat(stat: StringName) -> float:
	return _upgrades.get_stat(stat, 1.0) if _upgrades != null else 1.0
