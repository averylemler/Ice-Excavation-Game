class_name PitStuckGuard
extends Node
## Frees the local player if they end up inside the ice (Avery got stuck in
## the ice a couple of times, BUGS B-017): when the player's eyes have been in
## solid ice for a moment, they are lifted to the first spot above with room
## to stand. Reads the ice data only; moves only the local player.
## Must NOT change ice or game state.

## Eyes this deep in the ice (m, negative distance) count as stuck.
const STUCK_DEPTH: float = 0.05
## Seconds stuck before the lift (a quick clip while climbing is fine).
const STUCK_SECONDS: float = 1.0
## Free space (m) needed above the spot the player is lifted to.
const HEADROOM: float = 1.9
## Search steps (m) going up, as far as a little above the surface.
const STEP: float = 0.05
const ABOVE_SURFACE: float = 3.0

var _player: PlayerController = null
var _terrain: PitTerrain = null
var _stuck_for: float = 0.0
## Times the guard lifted the player (debug overlay).
var lifts: int = 0


## Watches `player` against `terrain`'s ice.
func bind(player: PlayerController, terrain: PitTerrain) -> void:
	_player = player
	_terrain = terrain
	_stuck_for = 0.0


## Lines for the debug overlay's Player panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["stuck guard: in ice %.1f s, lifts %d" % [_stuck_for, lifts]])


## True if the eyes are inside solid ice.
func is_in_ice() -> bool:
	if not is_instance_valid(_player) or _terrain == null or _player.noclip:
		return false
	return _terrain.sample(_terrain.to_local(_player.head.global_position)) < -STUCK_DEPTH


## Pit-space spot above `feet` with HEADROOM of air, or Vector3.INF if none.
func free_spot_above(feet: Vector3) -> Vector3:
	var y: float = feet.y
	while y < _terrain.surface_y() + ABOVE_SURFACE:
		if _is_air_column(Vector3(feet.x, y, feet.z)):
			return Vector3(feet.x, y + STEP, feet.z)
		y += STEP
	return Vector3.INF


func _physics_process(delta: float) -> void:
	if not is_in_ice():
		_stuck_for = 0.0
		return
	_stuck_for += delta
	if _stuck_for < STUCK_SECONDS:
		return
	_stuck_for = 0.0
	var spot: Vector3 = free_spot_above(_terrain.to_local(_player.global_position))
	if spot != Vector3.INF:
		_player.teleport_to(_terrain.to_global(spot))
		lifts += 1


func _is_air_column(feet: Vector3) -> bool:
	var h: float = 0.0
	while h <= HEADROOM:
		if _terrain.sample(feet + Vector3.UP * h) < 0.0:
			return false
		h += STEP
	return true
