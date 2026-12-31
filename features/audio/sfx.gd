class_name Sfx
## Plays one sound from data/audio/sounds/ by its id, on this PC only:
## Sfx.at() somewhere in the world, Sfx.flat() in both ears (menus, rewards).
## The node it makes frees itself when the sound ends. Too many at once or too
## far away to hear: nothing is made. Any feature may call it.
## Must NOT know about game state.

const FOLDER: String = "res://data/audio/sounds"

static var _sounds: Dictionary[StringName, SoundDefinition] = {}
static var _voices: Dictionary[StringName, Array] = {}  # id -> players still playing
static var _last_msec: Dictionary[StringName, int] = {}
## Sounds started this session, by id (debug panel, tests).
static var counts: Dictionary[StringName, int] = {}


## The sound with this id, or null (and an error in the log).
static func sound(id: StringName) -> SoundDefinition:
	if _sounds.is_empty():
		for res: Resource in ResourceCatalog.load_all(FOLDER):
			var def: SoundDefinition = res as SoundDefinition
			for stream: AudioStream in def.streams:
				if stream is AudioStreamOggVorbis:
					(stream as AudioStreamOggVorbis).loop = def.loops
			_sounds[def.id] = def
	if not _sounds.has(id):
		Log.error(&"audio", "No sound called '%s' in %s" % [id, FOLDER])
		return null
	return _sounds[id]


## Every sound's id, sorted.
static func ids() -> Array[StringName]:
	sound(&"click")
	var list: Array[StringName] = _sounds.keys()
	list.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return list


## Plays `id` at a point in the world. Returns the player, or null if it
## can't be heard from here.
static func at(parent: Node, id: StringName, where: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer3D:
	var def: SoundDefinition = sound(id)
	if def == null or not parent.is_inside_tree() or not in_earshot(parent, where, def.max_distance_m) or not _may_play(def):
		return null
	var player: AudioStreamPlayer3D = make_3d(def)
	player.volume_db += volume_db
	player.max_db = clampf(player.volume_db, -24.0, 6.0)
	player.pitch_scale = _pitch(def, pitch)
	parent.add_child(player)
	player.global_position = where
	player.finished.connect(player.queue_free)
	player.play()
	_started(def, player)
	return player


## Plays `id` the same in both ears.
static func flat(parent: Node, id: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	var def: SoundDefinition = sound(id)
	if def == null or not parent.is_inside_tree() or not _may_play(def):
		return null
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = def.streams.pick_random()
	player.bus = def.bus()
	player.volume_db = def.volume_db + volume_db
	player.pitch_scale = _pitch(def, pitch)
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	_started(def, player)
	return player


## A player set up for `def` (not in the tree yet): SoundLoops keeps its own.
static func make_3d(def: SoundDefinition) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	player.stream = def.streams.pick_random()
	player.bus = def.bus()
	player.volume_db = def.volume_db
	player.unit_size = def.full_volume_m
	player.max_db = clampf(def.volume_db, -24.0, 6.0)  # no louder than recorded, however close
	player.max_distance = def.max_distance_m
	player.attenuation_filter_db = -14.0
	return player


## True if the camera is within `metres` of `where` (or there is no camera yet).
static func in_earshot(node: Node, where: Vector3, metres: float) -> bool:
	var camera: Camera3D = node.get_viewport().get_camera_3d()
	return camera == null or camera.global_position.distance_squared_to(where) <= metres * metres


# False while the sound is limited: played a moment ago, or too many at once.
static func _may_play(def: SoundDefinition) -> bool:
	if def.streams.is_empty() or Time.get_ticks_msec() - _last_msec.get(def.id, -100000) < int(def.min_gap * 1000.0):
		return false
	var before: Array = _voices.get(def.id, [])
	var playing: Array = before.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	_voices[def.id] = playing
	return playing.size() < def.max_voices


static func _started(def: SoundDefinition, player: Node) -> void:
	_last_msec[def.id] = Time.get_ticks_msec()
	_voices[def.id].append(player)
	counts[def.id] = counts.get(def.id, 0) + 1


static func _pitch(def: SoundDefinition, pitch: float) -> float:
	return maxf(0.05, pitch * randf_range(1.0 - def.pitch_spread, 1.0 + def.pitch_spread))
