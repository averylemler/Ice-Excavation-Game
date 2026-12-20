class_name SleepService
extends Node
## Who is asleep in the tent's sleeping bag, and sleeping through the night
## (Avery: players can sleep through the night in the tent). Host authority:
## request_sleep(true / false) -> host _apply_sleep() -> _on_sleepers_applied()
## on every PC. Once every player in the game is asleep (alone: at once) the
## host jumps the clock to sunrise (DayNightService.host_skip_to_sunrise, a
## fresh sunrise, so bears are paid), saves the game (a save point) and
## sends _on_slept_applied() to every PC. Sleep is allowed at night and from
## SurvivalConfig.sleep_before_sunset before it. Nothing is saved: a loaded
## game starts with everyone awake.
## Must NOT move players or change warmth (SleepView and the level do that).

## Every PC: the list of sleeping players changed.
signal sleepers_changed(sleepers: Array[int])
## Every PC: everyone slept through the night; it is now sunrise of `day`.
signal slept(day: int)

@export var config: SurvivalConfig

## Peer ids of the players lying in the sleeping bag (every PC keeps a copy).
var sleepers: Array[int] = []

var _clock: DayNightService = null


func _ready() -> void:
	assert(config != null, "SleepService needs a SurvivalConfig")
	Net.peer_left.connect(func(peer_id: int) -> void:
		if Net.is_host() and sleepers.has(peer_id):
			_apply_sleep(peer_id, false))


## The day and night clock the night is slept away on.
func setup(clock: DayNightService) -> void:
	_clock = clock


## True if it is late enough to sleep (night, or just before sunset).
func can_sleep() -> bool:
	if _clock == null:
		return false
	return _clock.is_night() or _clock.seconds_to_change() <= config.sleep_before_sunset


## True if the local player is asleep.
func is_asleep(peer_id: int = Net.local_peer_id()) -> bool:
	return sleepers.has(peer_id)


## Players in the game (alone: just this PC).
func player_count() -> int:
	return maxi(Net.get_peers().size(), 1)


## Asks to get into (true) or out of (false) the sleeping bag.
func request_sleep(on: bool) -> void:
	if Net.is_host():
		_apply_sleep(Net.local_peer_id(), on)
	else:
		_rpc_request_sleep.rpc_id(Net.HOST_PEER_ID, on)


## Lines for the debug overlay's "Survival" panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"asleep %d of %d %s  can sleep now %s" % [sleepers.size(), player_count(), str(sleepers), can_sleep()],
	])


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_sleep(on: bool) -> void:
	if Net.is_host():
		_apply_sleep(multiplayer.get_remote_sender_id(), on)


## HOST ONLY. Puts `peer_id` in or out of the bag; sleeps the night away
## once everyone is in.
func _apply_sleep(peer_id: int, on: bool) -> void:
	if on and not can_sleep():
		Net.notify_peer(peer_id, "You can only sleep at night (from just before sunset).")
		return
	var list: Array[int] = sleepers.duplicate()
	if on and not list.has(peer_id):
		list.append(peer_id)
	elif not on:
		list.erase(peer_id)
	_on_sleepers_applied(list)
	_on_sleepers_applied_remote.rpc(list)
	if on and list.size() >= player_count():
		_clock.host_skip_to_sunrise()
		_on_slept_applied(_clock.day())
		_on_slept_applied_remote.rpc(_clock.day())
		SaveService.save_now()


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_sleepers_applied_remote(list: Array) -> void:
	var ids: Array[int] = []
	for id: Variant in list:
		var peer: int = id
		ids.append(peer)
	_on_sleepers_applied(ids)


## Host -> other peers.
@rpc("authority", "call_remote", "reliable")
func _on_slept_applied_remote(day: int) -> void:
	_on_slept_applied(day)


## Every PC: store who is asleep.
func _on_sleepers_applied(list: Array[int]) -> void:
	sleepers = list.duplicate()
	sleepers_changed.emit(sleepers)


## Every PC: the night is over; everyone wakes up.
func _on_slept_applied(day: int) -> void:
	sleepers.clear()
	sleepers_changed.emit(sleepers)
	slept.emit(day)
