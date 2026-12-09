class_name ColdMeter
extends Node
## The local player's warmth. Deep in the pit (below ColdConfig.start_depth)
## warmth drains, faster the deeper you are; jackets (stat cold_drain) slow
## that down. Cold makes you walk slower, and at zero warmth for a few seconds
## you hurry back to camp to warm up. Near the surface it comes back.
## Warmth belongs to the player's own body, like its position: each PC runs
## the meter for its own player, nothing is sent or saved (DECISIONS
## 2026-12-09 "Deep cold"). Made by the level for the local player.
## Must NOT change money, packs, ice or upgrades.

## Emitted when warmth changes (every frame it moves). chill = 0 (warm
## enough) to 1 (frozen), for the HUD's frost.
signal warmth_changed(warmth: float, max_warmth: float, chill: float)
## A short message for the HUD ("You're getting cold...").
signal message(text: String)

@export var config: ColdConfig

## Current warmth (0..max_warmth).
var warmth: float = 100.0
## Cheat: no cold at all.
var disabled: bool = false

var _player: PlayerController = null
var _camp: Node3D = null
var _upgrades: UpgradeService = null
var _frozen_for: float = 0.0
var _warned: bool = false


## Starts following `player`; `camp` is where a frozen player is sent.
func bind(player: PlayerController, camp: Node3D, upgrades: UpgradeService) -> void:
	_player = player
	_camp = camp
	_upgrades = upgrades
	warmth = config.max_warmth


## Depth (m) of the player below the original ice surface (world y = 0).
func depth() -> float:
	return maxf(0.0, -_player.global_position.y) if _valid() else 0.0


## Warmth lost per second at `at_depth` with the team's jackets (0 above start_depth).
func drain_at(at_depth: float) -> float:
	if at_depth <= config.start_depth:
		return 0.0
	var base: float = config.drain_at_start + config.drain_per_metre * (at_depth - config.start_depth)
	return base * (_upgrades.get_stat(StatIds.COLD_DRAIN, 1.0) if _upgrades != null else 1.0)


## 0 while warm enough, rising to 1 at zero warmth.
func chill() -> float:
	return clampf(1.0 - warmth / config.chilly_below, 0.0, 1.0)


## Lines for the debug overlay's cold panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"warmth %.0f / %.0f  chill %.2f  depth %.1f m%s" % [warmth, config.max_warmth, chill(), depth(), "  (off)" if disabled else ""],
		"drain here %.2f/s (jacket x%.2f), frozen for %.1f s" % [drain_at(depth()),
			_upgrades.get_stat(StatIds.COLD_DRAIN, 1.0) if _upgrades != null else 1.0, _frozen_for],
	])


## Sets warmth directly (cheats, tests).
func set_warmth(value: float) -> void:
	warmth = clampf(value, 0.0, config.max_warmth)
	_apply()


func _process(delta: float) -> void:
	if not _valid():
		return
	var d: float = depth()
	if disabled:
		warmth = config.max_warmth
	elif d > config.start_depth:
		warmth = maxf(0.0, warmth - drain_at(d) * delta)
	else:
		warmth = minf(config.max_warmth, warmth + config.recover_per_second * delta)
	if warmth <= 0.0:
		_frozen_for += delta
		if _frozen_for >= config.freeze_seconds:
			_freeze()
	else:
		_frozen_for = 0.0
	if warmth < config.chilly_below and not _warned:
		_warned = true
		message.emit("You're getting cold. Head up to warm up (an Insulated Jacket helps).")
	elif warmth >= config.max_warmth * 0.9:
		_warned = false
	_apply()


func _apply() -> void:
	if _valid():
		_player.speed_scale = lerpf(1.0, config.slowest_speed, chill())
	warmth_changed.emit(warmth, config.max_warmth, chill())


func _freeze() -> void:
	_frozen_for = 0.0
	warmth = config.warmth_after_freeze
	if _camp != null:
		_player.teleport_to(_camp.global_position)
	message.emit("Too cold! You hurried back up to camp to warm up.")


func _valid() -> bool:
	return _player != null and is_instance_valid(_player)
