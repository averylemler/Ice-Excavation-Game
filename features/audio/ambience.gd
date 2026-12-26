class_name Ambience
extends Node
## The air around you: wind over the camp (a lonelier one at night) that dies
## away as you climb down, the hollow hum of the pit, far-off drips, the echo
## that grows with depth, and Bearville's bustle. Also behind the title screen.
## Must NOT change game state.

const SILENT_DB: float = -60.0

var _config: AudioConfig = AudioConfig.shared()
var _wind: AudioStreamPlayer = null
var _night_wind: AudioStreamPlayer = null
var _pit_air: AudioStreamPlayer = null
var _loops: SoundLoops = null
var _town: Node3D = null
var _sheltered: Callable = Callable()
var _depth: float = 0.0  # followed slowly
var _shelter: float = 0.0
var _drip_left: float = 12.0


## In the pit level: `town` is the middle of Bearville and `sheltered` says
## whether the local player is in the tent.
func bind(loops: SoundLoops, town: Node3D, sheltered: Callable) -> void:
	_loops = loops
	_town = town
	_sheltered = sheltered


## Share (0..1) of [day wind, night wind, pit air] at `depth` metres down
## when it is `dark` (0 day .. 1 night).
static func shares(depth: float, dark: float, config: AudioConfig) -> Vector3:
	var open: float = 1.0 - smoothstep(0.0, config.wind_gone_depth, depth)
	return Vector3(open * (1.0 - dark), open * dark, smoothstep(0.5, config.pit_air_depth, depth))


## Lines for the debug overlay's "Sound" panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["air: %.1f m down, wind %.0f dB, night wind %.0f dB, pit %.0f dB, next drip %.0f s" % [_depth,
		_wind.volume_db, _night_wind.volume_db, _pit_air.volume_db, _drip_left]])


func _ready() -> void:
	_wind = _start(&"wind")
	_night_wind = _start(&"wind_night")
	_pit_air = _start(&"pit_air")
	if _loops == null:  # behind the title screen
		_set_levels(Vector3(0.75, 0.0, 0.4), _config.title_db)


func _exit_tree() -> void:
	_set_echo(_config.echo_at_top)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _loops == null or camera == null:
		return
	var follow: float = minf(1.0, delta / maxf(_config.ambience_follow, 0.01))
	_depth = lerpf(_depth, maxf(0.0, -camera.global_position.y), follow)
	_shelter = lerpf(_shelter, 1.0 if _sheltered.is_valid() and _sheltered.call() else 0.0, follow)
	var dark: float = GameSession.day_night.darkness() if GameSession.day_night != null else 0.0
	_set_levels(shares(_depth, dark, _config), _config.tent_db * _shelter)
	_set_echo(lerpf(_config.echo_at_top, _config.echo_deep, smoothstep(0.5, _config.echo_depth, _depth)))
	if is_instance_valid(_town) and dark < 0.5 and GameSession.village != null and not GameSession.village.buildings.is_empty():
		_loops.hold("town", &"town", _town.global_position + Vector3.UP * 1.5)
	if _depth > _config.pit_air_depth * 0.5:
		_drip_left -= delta
		if _drip_left <= 0.0:
			_drip_left = randf_range(_config.drip_seconds.x, _config.drip_seconds.y)
			var aside: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(4.0, 9.0)
			Sfx.at(_loops, &"cave_drip", camera.global_position + Vector3(aside.x, randf_range(-1.5, 2.0), aside.y))


func _set_levels(share: Vector3, extra_db: float) -> void:
	var players: Array[AudioStreamPlayer] = [_wind, _night_wind, _pit_air]
	var ids: Array[StringName] = [&"wind", &"wind_night", &"pit_air"]
	for i: int in players.size():
		players[i].volume_db = maxf(SILENT_DB, Sfx.sound(ids[i]).volume_db + extra_db + linear_to_db(maxf(share[i], 0.001)))


func _start(id: StringName) -> AudioStreamPlayer:
	var def: SoundDefinition = Sfx.sound(id)
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = def.streams[0]
	player.bus = def.bus()
	player.volume_db = SILENT_DB
	add_child(player)
	player.play(randf() * player.stream.get_length())
	return player


static func _set_echo(wet: float) -> void:
	var bus: int = AudioServer.get_bus_index(&"Effects")
	if bus >= 0 and AudioServer.get_bus_effect_count(bus) > 0:
		(AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb).wet = wet
