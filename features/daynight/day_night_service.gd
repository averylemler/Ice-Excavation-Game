class_name DayNightService
extends Node
## The day and night clock (Avery: 12 minutes of day, then 12 of night).
## Owns one number, `elapsed`: seconds of play since the first sunrise of
## this save. A day starts at sunrise, so "Day 3" is the third sunrise.
## The host's clock is the real one; every PC advances its own copy each
## frame and the host sends its time every sync_seconds (and on any change)
## so the copies stay together. request_set_time / request_set_speed ->
## _apply_* (host) -> _on_time_applied (every PC). Saved as section
## "day_night", sent to joining players with the rest of the save.
## The look (sky, sun, lanterns) is DayNightView; this only keeps time.
## Must NOT change any other system's state (bears are paid by
## WorkerService, which reads day()).

## Every PC: the sun came up on day `day` (fresh = it just happened in play,
## not from a save, a join or a cheat jumping the clock).
signal day_started(day: int, fresh: bool)
## Every PC: the sun went down on day `day`.
signal night_started(day: int, fresh: bool)
## Every PC: dusk_warning_seconds before sunset.
signal dusk_near(day: int)

@export var config: DayNightConfig

## Seconds of play since the first sunrise (every PC keeps a copy).
var elapsed: float = 0.0
## Clock speed (1 = real time). Cheat `time_speed`; 0 = stopped.
var speed: float = 1.0

var _sync_left: float = 0.0
var _last_day: int = 0
var _was_night: bool = false
var _warned_day: int = 0


func _ready() -> void:
	assert(config != null, "DayNightService needs a DayNightConfig")
	_set_elapsed(config.start_seconds)


## Seconds from one sunrise to the next.
func cycle_seconds() -> float:
	return config.day_seconds + config.night_seconds


## Seconds since this day's sunrise (0 .. cycle_seconds()).
func time_of_day() -> float:
	return fposmod(elapsed, cycle_seconds())


## Which day it is (1 = the first one).
func day() -> int:
	return floori(elapsed / cycle_seconds()) + 1


## True from sunset to sunrise.
func is_night() -> bool:
	return time_of_day() >= config.day_seconds


## How dark it is outside: 0 = full day, 1 = full night, in between at dusk
## and dawn (over twilight_seconds).
func darkness() -> float:
	return darkness_at(time_of_day())


## darkness() at `t` seconds after sunrise.
func darkness_at(t: float) -> float:
	var h: float = maxf(config.twilight_seconds * 0.5, 0.01)
	var cycle: float = cycle_seconds()
	if t < config.day_seconds * 0.5:
		return 1.0 - smoothstep(-h, h, t)
	if t < config.day_seconds + config.night_seconds * 0.5:
		return smoothstep(config.day_seconds - h, config.day_seconds + h, t)
	return 1.0 - smoothstep(cycle - h, cycle + h, t)


## How far the sun has crossed the sky: 0 at sunrise, 0.5 at noon, 1 at
## sunset (stays 0 or 1 at night).
func sun_progress() -> float:
	return clampf(time_of_day() / config.day_seconds, 0.0, 1.0)


## Seconds until the next sunrise (bears are paid then).
func seconds_to_sunrise() -> float:
	return cycle_seconds() - time_of_day()


## Seconds until the next sunset, or sunrise at night.
func seconds_to_change() -> float:
	var t: float = time_of_day()
	return config.day_seconds - t if t < config.day_seconds else cycle_seconds() - t


## HOST ONLY. Everyone slept through the night (SleepService): the clock
## jumps to the next sunrise and that sunrise fires as a fresh one on every
## PC (a new day: bears are paid). Called from SleepService._apply_sleep.
func host_skip_to_sunrise() -> void:
	assert(Net.is_host(), "host_skip_to_sunrise runs on the host")
	var target: float = day() * cycle_seconds()
	_on_skip_applied(target)
	_on_skip_applied_remote.rpc(target)


## Asks to jump the clock to `t` seconds after sunrise of the current day
## (cheat `time`). The host moves it; no day is skipped or paid.
func request_set_time(t: float) -> void:
	if Net.is_host():
		_apply_set_time(t)
	else:
		_rpc_set_time.rpc_id(Net.HOST_PEER_ID, t)


## Asks to run the clock `p_speed` times as fast (cheat `time_speed`).
func request_set_speed(p_speed: float) -> void:
	if Net.is_host():
		_apply_set_speed(p_speed)
	else:
		_rpc_set_speed.rpc_id(Net.HOST_PEER_ID, p_speed)


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"elapsed": elapsed, "speed": speed}


## Restores get_snapshot() data. Older saves have none: a fresh morning.
func load_snapshot(data: Dictionary) -> void:
	var saved_elapsed: float = data.get("elapsed", config.start_seconds)
	var saved_speed: float = data.get("speed", 1.0)
	_on_time_applied(saved_elapsed, saved_speed)


## Lines for the debug overlay's "Day / night" panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"day %d, %s  %s  (%.0f s into the day, speed x%.1f)" % [day(), "night" if is_night() else "day",
			clock_text(), time_of_day(), speed],
		"darkness %.2f  sun %.2f  %.0f s to %s" % [darkness(), sun_progress(), seconds_to_change(),
			"sunrise" if is_night() else "sunset"],
		"bears are paid at sunrise (in %.0f s)" % seconds_to_sunrise(),
	])


## The time in hours, 0..24 (6 at sunrise, 18 at sunset).
func clock_hours() -> float:
	var t: float = time_of_day()
	var hours: float = 6.0 + (t / config.day_seconds * 12.0 if t < config.day_seconds \
			else 12.0 + (t - config.day_seconds) / config.night_seconds * 12.0)
	return fposmod(hours, 24.0)


## The time as a 24 h clock face ("06:00" at sunrise, "18:00" at sunset),
## for the HUD and the debug panel.
func clock_text() -> String:
	var minutes: int = floori(clock_hours() * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func _process(delta: float) -> void:
	elapsed += delta * speed
	_check_crossings(true)
	if not Net.is_host():
		return
	_sync_left -= delta
	if _sync_left <= 0.0:
		_sync_left = config.sync_seconds
		_on_time_applied_remote.rpc(elapsed, speed)


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_time(t: float) -> void:
	if Net.is_host():
		_apply_set_time(t)


## Client -> host.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_speed(p_speed: float) -> void:
	if Net.is_host():
		_apply_set_speed(p_speed)


## HOST ONLY. Moves the clock within the current day.
func _apply_set_time(t: float) -> void:
	var start: float = (day() - 1) * cycle_seconds()
	var target: float = start + clampf(t, 0.0, cycle_seconds() - 0.01)
	_on_time_applied(target, speed)
	_on_time_applied_remote.rpc(elapsed, speed)


## HOST ONLY. Sets the clock speed.
func _apply_set_speed(p_speed: float) -> void:
	_on_time_applied(elapsed, maxf(p_speed, 0.0))
	_on_time_applied_remote.rpc(elapsed, speed)


## Host -> other peers: the host's time (also the regular sync).
@rpc("authority", "call_remote", "reliable")
func _on_time_applied_remote(p_elapsed: float, p_speed: float) -> void:
	_on_time_applied(p_elapsed, p_speed)


## Host -> other peers: everyone slept until sunrise.
@rpc("authority", "call_remote", "reliable")
func _on_skip_applied_remote(target: float) -> void:
	_on_skip_applied(target)


## Every PC: jump to just before `target` (the next sunrise) quietly, then
## step over it so the sunrise fires as fresh.
func _on_skip_applied(target: float) -> void:
	_set_elapsed(target - config.sync_seconds * 0.01)
	elapsed = target
	_check_crossings(true)


## Every PC: take this time. A small correction (a regular sync) still lets
## sunrise and sunset fire as usual; a jump (load, join, cheat) doesn't.
func _on_time_applied(p_elapsed: float, p_speed: float) -> void:
	speed = p_speed
	var jump: bool = absf(p_elapsed - elapsed) > maxf(config.sync_seconds, 1.0) * 2.0
	if jump:
		_set_elapsed(p_elapsed)
	else:
		elapsed = p_elapsed
		_check_crossings(true)


# Moves the clock without firing sunrise or sunset for what was skipped,
# then tells listeners which half of the day it now is (fresh = false).
func _set_elapsed(value: float) -> void:
	elapsed = maxf(value, 0.0)
	_last_day = day()
	_was_night = is_night()
	_warned_day = _last_day if seconds_to_change() < config.dusk_warning_seconds or _was_night else 0
	if _was_night:
		night_started.emit(_last_day, false)
	else:
		day_started.emit(_last_day, false)


# Fires sunrise, sunset and the dusk warning once each as the clock passes them.
func _check_crossings(fresh: bool) -> void:
	var now_day: int = day()
	var night: bool = is_night()
	if now_day != _last_day:
		_last_day = now_day
		_was_night = night
		day_started.emit(now_day, fresh)
	elif night != _was_night:
		_was_night = night
		if night:
			night_started.emit(now_day, fresh)
		else:
			day_started.emit(now_day, fresh)
	if not night and _warned_day != now_day and seconds_to_change() <= config.dusk_warning_seconds:
		_warned_day = now_day
		dusk_near.emit(now_day)
