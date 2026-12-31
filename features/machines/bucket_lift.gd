class_name BucketLift
extends Node
## The bucket lift half of MachineService (split to keep scripts short, like
## HopperList and ConveyorBelts): load a pack at the bottom, the bucket rides
## up, sells itself and comes back down. Players load it with E, hauler bears
## through host_load_bucket.
## request_* -> _apply_* (host) -> _on_bucket_applied (every PC). World space.
## Must NOT change money or packs except through EconomyService/InventoryService host_* calls.

## Every PC: bucket state. phase: 0 waiting at the bottom, 1 going up, 2 coming down.
signal bucket_changed(litres: float, phase: int, seconds: float)

enum Phase { BOTTOM, UP, DOWN }

@export var config: MachineConfig

var bucket_litres: float = 0.0
var bucket_phase: int = Phase.BOTTOM

## World height of the ice surface (ladders reach above it). Set by the level.
var surface_world_y: float = 0.0
## Metres from the surface down to where the bucket rests. Set by the level
## from the ice on every PC (same everywhere).
var bucket_depth: float = 0.0
## World point on the ice surface under the lift's arm. Set by the level.
var lift_world: Vector3 = Vector3.ZERO

var _bucket_value: float = 0.0
var _bucket_rate: float = -1.0  # host: the ice layer's own value per litre (blocks), or -1
var _bucket_by_bear: bool = false  # host: a bear's load sells without a message
var _phase_left: float = 0.0  # host only


func _process(delta: float) -> void:
	if not Net.is_host() or bucket_phase == Phase.BOTTOM:
		return
	_phase_left -= delta
	if _phase_left > 0.0:
		return
	if bucket_phase == Phase.UP:
		var dollars: int = GameSession.economy.host_sell_ice(_bucket_value, &"lift", bucket_litres, _bucket_rate)
		for peer: int in (Net.get_peers() if not _bucket_by_bear else ([] as Array[int])):
			Net.notify_peer(peer, "The bucket lift sold %s of ice for $%d" % [IceWeight.tag(bucket_litres), dollars])
		_set_bucket(0.0, 0.0, Phase.DOWN, trip_seconds())
	else:
		_set_bucket(0.0, 0.0, Phase.BOTTOM, 0.0)


## True if the team bought the bucket lift.
func has_lift() -> bool:
	return GameSession.owns(config.lift_upgrade)


## Seconds for one trip at the current depth (winch upgrades: stat lift_trip).
func trip_seconds() -> float:
	return (config.trip_base_seconds + config.trip_seconds_per_metre * bucket_depth) * _stat(StatIds.LIFT_TRIP, 1.0)


## Litres the bucket holds (Bigger Bucket: stat bucket_capacity).
func bucket_capacity() -> float:
	return _stat(StatIds.BUCKET_CAPACITY, config.bucket_capacity)


## Asks to tip your pack into the bucket and send it up. Anyone may call.
func request_load_bucket() -> void:
	if Net.is_host():
		_apply_load_bucket(Net.local_peer_id())
	else:
		_rpc_load_bucket.rpc_id(Net.HOST_PEER_ID)


## World position under the lift's rope where the bucket rests.
func bucket_world() -> Vector3:
	return Vector3(lift_world.x, surface_world_y - bucket_depth, lift_world.z)


## HOST ONLY. A hauler bear tips up to `litres` (worth `value`, `rate`: see
## EconomyService.host_sell_ice) into the waiting bucket and sends it up.
## Returns the litres that fit, 0 while the bucket is away.
func host_load_bucket(litres: float, value: float, rate: float) -> float:
	assert(Net.is_host())
	if bucket_phase != Phase.BOTTOM or litres <= 0.01:
		return 0.0
	var take: float = minf(litres, bucket_capacity())
	_apply_send_bucket(take, value * take / litres, rate, true)
	return take


func _stat(stat: StringName, base: float) -> float:
	return GameSession.stat(stat, base)


# Every PC: empty at the bottom (a new pit, a load).
func _reset_bucket() -> void:
	_phase_left = 0.0
	_bucket_value = 0.0
	_on_bucket_applied(0.0, Phase.BOTTOM, 0.0)


func _bucket_debug_line() -> String:
	return "lift %s: bucket %.0f L, phase %s, depth %.1f m, trip %.1f s" % [
		"owned" if has_lift() else "not bought", bucket_litres, Phase.keys()[bucket_phase], bucket_depth, trip_seconds()]


@rpc("any_peer", "call_remote", "reliable")
func _rpc_load_bucket() -> void:
	if Net.is_host():
		_apply_load_bucket(multiplayer.get_remote_sender_id())


## HOST ONLY. Moves the caller's ice into the bucket and starts the trip up.
func _apply_load_bucket(peer_id: int) -> void:
	if not has_lift():
		Net.notify_peer(peer_id, "Buy the Bucket Lift in the shop first.")
		return
	if bucket_phase != Phase.BOTTOM:
		Net.notify_peer(peer_id, "The bucket is on its way. Wait for it to come back down.")
		return
	var have: float = GameSession.inventory.get_litres(peer_id)
	if have <= 0.01:
		Net.notify_peer(peer_id, "Your pack is empty.")
		return
	var take: float = minf(have, bucket_capacity())
	var value: float = GameSession.inventory.get_value(peer_id) * take / have
	GameSession.inventory.host_remove_ice(peer_id, take)
	_apply_send_bucket(take, value, -1.0, false)
	Net.notify_peer(peer_id, "Bucket loaded with %s. Up it goes!" % IceWeight.tag(take))


## HOST ONLY. The only place a loaded bucket starts its way up.
func _apply_send_bucket(litres: float, value: float, rate: float, by_bear: bool) -> void:
	_bucket_rate = rate
	_bucket_by_bear = by_bear
	_set_bucket(litres, value, Phase.UP, trip_seconds())


func _set_bucket(litres: float, value: float, phase: int, seconds: float) -> void:
	_bucket_value = value
	_phase_left = seconds
	_on_bucket_applied(litres, phase, seconds)
	_on_bucket_applied_remote.rpc(litres, phase, seconds)


@rpc("authority", "call_remote", "reliable")
func _on_bucket_applied_remote(litres: float, phase: int, seconds: float) -> void:
	_on_bucket_applied(litres, phase, seconds)


## Every PC.
func _on_bucket_applied(litres: float, phase: int, seconds: float) -> void:
	bucket_litres = litres
	bucket_phase = phase
	bucket_changed.emit(litres, phase, seconds)
