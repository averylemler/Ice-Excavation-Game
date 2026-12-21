class_name Headlamp
extends Node3D
## The local player's lights deep in the pit: a faint glow around you, and a
## beam where you look once the team owns a headlamp (stat `headlamp`, from
## the Headlamp and Miner's Lamp upgrades). The ice shader keeps sunlight
## out of the deep pit, so these are what you see by down there; they also
## come on anywhere at night (DayNightService).
## Lights belong to the player's own view, like warmth: each PC runs its own,
## nothing is sent or saved. A child of PitSiteHazards that follows the camera:
## it must outlive the player, who is replaced on joining a game (BUGS B-046).
## Must NOT change game state: it only reads upgrades.

@export var config: HeadlampConfig

## Cheat: force this lamp level (-1 = use the team's upgrades).
var forced_level: int = -1

var _upgrades: UpgradeService = null
var _beam: SpotLight3D = SpotLight3D.new()
var _glow: OmniLight3D = OmniLight3D.new()
var _on: float = 0.0  # 0 = off, 1 = fully on (fades)


## Follows `camera` until it is freed (or the next bind) and reads the lamp level from `upgrades`.
func bind(camera: Camera3D, upgrades: UpgradeService) -> void:
	_upgrades = upgrades
	var follow: RemoteTransform3D = RemoteTransform3D.new()  # freed with the camera; the lamp stays
	follow.name = "HeadlampFollow"
	camera.add_child(follow)
	follow.remote_path = follow.get_path_to(self)


## Headlamp level in use: 0 = none, 1.. = index into config.lamp_ranges + 1.
func level() -> int:
	if forced_level >= 0:
		return mini(forced_level, config.lamp_ranges.size())
	var owned: int = roundi(_upgrades.get_stat(StatIds.HEADLAMP, 0.0)) if _upgrades != null else 0
	return clampi(owned, 0, config.lamp_ranges.size())


## Depth (m) of the camera below the original ice surface (world y = 0).
func depth() -> float:
	return maxf(0.0, -global_position.y) if is_inside_tree() else 0.0


## Lines for the debug overlay's headlamp panel.
func debug_lines() -> PackedStringArray:
	var lv: int = level()
	return PackedStringArray([
		"level %d%s  on %.2f  depth %.1f m" % [lv, " (forced)" if forced_level >= 0 else "", _on, depth()],
		"beam %.1f m x%.1f  glow %.1f m x%.2f" % [_beam.spot_range, _beam.light_energy,
			_glow.omni_range, _glow.light_energy],
	])


func _ready() -> void:
	name = "Headlamp"
	_glow.name = "Glow"
	_glow.shadow_enabled = false
	add_child(_glow)
	_beam.name = "Beam"
	_beam.shadow_enabled = false  # the ice casts no shadows anyway (too costly)
	_beam.position = Vector3(0.0, 0.1, 0.0)  # on the forehead
	add_child(_beam)
	_apply()


func _process(delta: float) -> void:
	var want: float = 1.0 if depth() > config.on_below or _night() else 0.0
	_on = move_toward(_on, want, delta / maxf(config.fade_seconds, 0.01))
	_apply()


# Dark enough outside to need the lights (day and night cycle).
func _night() -> bool:
	return GameSession.day_night != null and GameSession.day_night.darkness() >= config.on_at_darkness


func _apply() -> void:
	if config == null:
		return
	_glow.omni_range = config.glow_range
	_glow.light_color = config.glow_color
	_glow.light_energy = config.glow_energy * _on
	_glow.visible = _on > 0.0
	var lv: int = level()
	_beam.visible = lv > 0 and _on > 0.0
	if lv > 0:
		var i: int = lv - 1
		_beam.spot_range = config.lamp_ranges[i]
		_beam.light_energy = (config.lamp_energies[i] if i < config.lamp_energies.size() else 1.0) * _on
		_beam.spot_angle = config.lamp_angles[i] if i < config.lamp_angles.size() else 35.0
		_beam.spot_attenuation = 0.8
		_beam.light_color = config.lamp_color
