class_name SoundLoops
extends Node3D
## Sounds that go on while something runs: motors, belts, winches, the
## heater. Whoever knows the thing is running calls hold() again and again;
## once nobody does, the loop fades out and is gone. Only the nearest
## AudioConfig.max_loops play. Must NOT know what the sounds are for.

var _config: AudioConfig = AudioConfig.shared()
var _held: Dictionary[String, Dictionary] = {}  # key -> {"id", "at", "left", "db", "pitch", "player", "fade"}


## Keeps loop `key` (one per machine) playing sound `id` at `at` for the next
## `seconds`.
func hold(key: String, id: StringName, at: Vector3, seconds: float = 0.4, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var entry: Dictionary = _held.get(key, {})
	if entry.is_empty() or entry["id"] != id:
		if not entry.is_empty():
			_drop(key)
		entry = {"id": id, "player": null, "fade": 0.0}
		_held[key] = entry
	entry["at"] = at
	entry["left"] = seconds
	entry["db"] = volume_db
	entry["pitch"] = pitch


## Ids of the loops playing right now (tests, debug).
func playing() -> Array[StringName]:
	var list: Array[StringName] = []
	for entry: Dictionary in _held.values():
		if entry["player"] != null:
			list.append(entry["id"])
	return list


func _process(delta: float) -> void:
	var near: Dictionary[String, bool] = _nearest()
	for key: String in _held.keys():
		var entry: Dictionary = _held[key]
		entry["left"] -= delta
		var wanted: bool = entry["left"] > 0.0 and near.has(key)
		var fade: float = move_toward(entry["fade"] as float, 1.0 if wanted else 0.0, delta / maxf(_config.loop_fade, 0.01))
		entry["fade"] = fade
		if wanted and entry["player"] == null:
			_start(entry)
		var player: AudioStreamPlayer3D = entry["player"]
		if player != null:
			player.global_position = entry["at"]
			player.pitch_scale = entry["pitch"]
			player.volume_db = Sfx.sound(entry["id"] as StringName).volume_db + (entry["db"] as float) + linear_to_db(maxf(fade, 0.001))
			player.max_db = clampf(player.volume_db, -24.0, 6.0)
			if fade <= 0.0:
				player.queue_free()
				entry["player"] = null
		if entry["left"] <= 0.0 and entry["player"] == null:
			_held.erase(key)


# Keys of the loops close enough to hear, nearest first up to the limit.
func _nearest() -> Dictionary[String, bool]:
	var out: Dictionary[String, bool] = {}
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return out
	var ear: Vector3 = camera.global_position
	var list: Array[Array] = []
	for key: String in _held:
		var far: float = ear.distance_to(_held[key]["at"] as Vector3)
		if far <= Sfx.sound(_held[key]["id"] as StringName).max_distance_m:
			list.append([far, key])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry: Array in list.slice(0, _config.max_loops):
		out[entry[1] as String] = true
	return out


func _start(entry: Dictionary) -> void:
	var player: AudioStreamPlayer3D = Sfx.make_3d(Sfx.sound(entry["id"] as StringName))
	add_child(player)
	player.global_position = entry["at"]
	player.volume_db = -60.0
	player.play(randf() * player.stream.get_length())  # two of the same machine don't hum in step
	entry["player"] = player


func _drop(key: String) -> void:
	var player: AudioStreamPlayer3D = _held[key]["player"]
	if player != null:
		player.queue_free()
	_held.erase(key)
