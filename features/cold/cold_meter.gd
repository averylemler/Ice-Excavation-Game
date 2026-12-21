class_name ColdMeter
extends Node
## The local player's warmth. Deep in the pit (below ColdConfig.start_depth)
## warmth drains, faster the deeper you are; jackets (stat cold_drain) slow
## that down. At night a player whose team owns no jacket loses warmth
## anywhere outside the tent (Avery: nights are deadly without a jacket).
## Cold makes you walk slower. At zero warmth for a few seconds you hurry
## back to camp to warm up, except on a night without a jacket: then you
## freeze to death (froze_to_death; the level ends the game). Near the
## surface by day, or in the tent, warmth comes back.
## Warmth belongs to the player's own body, like its position: each PC runs
## the meter for its own player, nothing is sent or saved (DECISIONS
## 2026-12-09 "Deep cold"). Made by the level for the local player.
## Must NOT change money, packs, ice or upgrades.

## Emitted when warmth changes (every frame it moves). chill = 0 (warm
## enough) to 1 (frozen), for the HUD's frost.
signal warmth_changed(warmth: float, max_warmth: float, chill: float)
## A short message for the HUD ("You're getting cold...").
signal message(text: String)
## The local player froze to death (a night without a jacket).
signal froze_to_death()

@export var config: ColdConfig

## Current warmth (0..max_warmth).
var warmth: float = 100.0
## Cheat: no cold at all.
var disabled: bool = false

var _player: PlayerController = null
var _camp: Node3D = null
var _upgrades: UpgradeService = null
var _clock: DayNightService = null
var _shelter: Node3D = null
var _frozen_for: float = 0.0
var _warned: bool = false


## Starts following `player`; `camp` is where a frozen player is sent.
func bind(player: PlayerController, camp: Node3D, upgrades: UpgradeService) -> void:
	_player = player
	_camp = camp
	_upgrades = upgrades
	warmth = config.max_warmth


## The day and night clock (nights are cold) and the tent's warm spot (the
## sleeping bag). Either may be null: no night cold / no shelter.
func set_night(clock: DayNightService, shelter: Node3D) -> void:
	if _clock != null and _clock.night_started.is_connected(_on_night_started):
		_clock.night_started.disconnect(_on_night_started)
		_clock.dusk_near.disconnect(_on_dusk_near)
	_clock = clock
	_shelter = shelter
	if clock != null:
		clock.night_started.connect(_on_night_started)
		clock.dusk_near.connect(_on_dusk_near)


## Depth (m) of the player below the original ice surface (world y = 0).
func depth() -> float:
	return maxf(0.0, -_player.global_position.y) if _valid() else 0.0


## Warmth lost per second at `at_depth` with the team's jackets (0 above start_depth).
func drain_at(at_depth: float) -> float:
	if at_depth <= config.start_depth:
		return 0.0
	var base: float = config.drain_at_start + config.drain_per_metre * (at_depth - config.start_depth)
	return base * (_upgrades.get_stat(StatIds.COLD_DRAIN, 1.0) if _upgrades != null else 1.0)


## True if the team owns a jacket that makes the night safe.
func has_jacket() -> bool:
	if _upgrades == null:
		return false
	for id: StringName in config.night_proof_upgrades:
		if _upgrades.is_owned(id):
			return true
	return false


## True while it is night and the team has no jacket: the night itself
## drains warmth, and freezing kills.
func night_is_deadly() -> bool:
	return _clock != null and _clock.is_night() and not has_jacket()


## True while the local player is in the tent (near the sleeping bag).
func sheltered() -> bool:
	if _shelter == null or not is_instance_valid(_shelter) or not _valid():
		return false
	var d: Vector3 = _player.global_position - _shelter.global_position
	return Vector2(d.x, d.z).length() <= config.shelter_radius and absf(d.y) < 3.0


## Warmth lost per second right now (deep cold plus the night's cold).
func drain_now() -> float:
	if sheltered():
		return 0.0
	return drain_at(depth()) + (config.night_drain if night_is_deadly() else 0.0)


## 0 while warm enough, rising to 1 at zero warmth.
func chill() -> float:
	return clampf(1.0 - warmth / config.chilly_below, 0.0, 1.0)


## Lines for the debug overlay's cold panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"warmth %.0f / %.0f  chill %.2f  depth %.1f m%s" % [warmth, config.max_warmth, chill(), depth(), "  (off)" if disabled else ""],
		"drain here %.2f/s (jacket x%.2f), frozen for %.1f s" % [drain_now(),
			_upgrades.get_stat(StatIds.COLD_DRAIN, 1.0) if _upgrades != null else 1.0, _frozen_for],
		"night deadly %s  jacket %s  in the tent %s" % [night_is_deadly(), has_jacket(), sheltered()],
	])


## Sets warmth directly (cheats, tests).
func set_warmth(value: float) -> void:
	warmth = clampf(value, 0.0, config.max_warmth)
	_apply()


func _process(delta: float) -> void:
	if not _valid():
		return
	var drain: float = drain_now()
	if disabled:
		warmth = config.max_warmth
	elif drain > 0.0:
		warmth = maxf(0.0, warmth - drain * delta)
	else:
		warmth = minf(config.max_warmth, warmth + config.recover_per_second * delta
				* (_upgrades.get_stat(StatIds.WARMTH_RECOVER, 1.0) if _upgrades != null else 1.0))
	if warmth <= 0.0:
		_frozen_for += delta
		if _frozen_for >= config.freeze_seconds:
			_freeze()
	else:
		_frozen_for = 0.0
	if warmth < config.chilly_below and not _warned:
		_warned = true
		message.emit("You're freezing! Get into the tent (an Insulated Jacket keeps the night out)."
				if night_is_deadly() else "You're getting cold. Head up to warm up (an Insulated Jacket helps).")
	elif warmth >= config.max_warmth * 0.9:
		_warned = false
	_apply()


func _apply() -> void:
	if _valid():
		_player.speed_scale = lerpf(1.0, config.slowest_speed, chill())
	warmth_changed.emit(warmth, config.max_warmth, chill())


func _freeze() -> void:
	_frozen_for = 0.0
	if night_is_deadly():
		froze_to_death.emit()
		return
	warmth = config.warmth_after_freeze
	if _camp != null:
		_player.teleport_to(_camp.global_position)
	message.emit("Too cold! You hurried back up to camp to warm up.")


func _on_night_started(_day: int, fresh: bool) -> void:
	if fresh and not has_jacket() and not disabled:
		message.emit("Night has fallen and you have no jacket. Get to the tent and sleep (E on the sleeping bag), or you'll freeze!")


func _on_dusk_near(_day: int) -> void:
	if not has_jacket() and not disabled:
		message.emit("The sun is going down. Nights are deadly without a jacket: sleep in the tent.")


func _valid() -> bool:
	return _player != null and is_instance_valid(_player)
