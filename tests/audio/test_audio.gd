extends TestCase
## Sound data and rules: every sound file is there, every tool sounds like
## something, limits hold, and the volume sliders move the right bus.

var _node: Node3D = null


func before_each() -> void:
	_node = Node3D.new()
	tree.root.add_child(_node)


func after_each() -> void:
	_node.queue_free()
	GameSettings.current().apply_audio()
	await wait_frames(1)


func test_every_sound_is_complete() -> void:
	check(Sfx.ids().size() >= 60, "%d sounds" % Sfx.ids().size())
	for id: StringName in Sfx.ids():
		var def: SoundDefinition = Sfx.sound(id)
		check(not def.streams.is_empty() and not def.streams.has(null), "%s has its files" % id)
		check(AudioServer.get_bus_index(def.bus()) > 0, "%s plays on a bus that exists" % id)
		check(def.max_distance_m > def.full_volume_m, "%s fades with distance" % id)
		for stream: AudioStream in def.streams:
			check(stream.get_length() > 0.01, "%s is not empty" % id)
			check_eq((stream as AudioStreamOggVorbis).loop, def.loops, "%s loops only if it should" % id)


func test_every_tool_makes_a_sound() -> void:
	for res: Resource in ResourceCatalog.load_all("res://data/tools"):
		var tool: ToolDefinition = res as ToolDefinition
		if tool == null:
			continue
		check(tool.hit_sound != &"" or tool.motor_sound != &"" or tool.cuts_lines(), "%s is not silent" % tool.id)
		for id: StringName in [tool.hit_sound, tool.motor_sound]:
			check(id == &"" or Sfx.ids().has(id), "%s: sound '%s' exists" % [tool.id, id])
		check(tool.motor_sound == &"" or Sfx.sound(tool.motor_sound).loops, "%s: the motor is a loop" % tool.id)


func test_every_named_event_sound_exists() -> void:
	for reason: StringName in CampSounds.MONEY:
		check(Sfx.ids().has(CampSounds.MONEY[reason]), "sound for money from %s" % reason)
	# Every sound id written in the code, so a typo can't slip through.
	var pattern: RegEx = RegEx.create_from_string("Sfx\\.(?:at|flat)\\([^\"]*?&\"(\\w+)\"")
	for dir: String in ["res://features/audio/", "res://features/cave_ins/"]:
		for file: String in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				for found: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(dir + file)):
					check(Sfx.ids().has(StringName(found.get_string(1))), "%s: '%s' exists" % [file, found.get_string(1)])


func test_ice_too_hard_sounds_thin() -> void:
	var tool: ToolDefinition = load("res://data/tools/ice_pick.tres") as ToolDefinition
	var good: Array = DigSounds.hit_for(tool, 1.0, AudioConfig.shared())
	var bounced: Array = DigSounds.hit_for(tool, 0.0, AudioConfig.shared())
	check((bounced[1] as float) < (good[1] as float) and (bounced[2] as float) > (good[2] as float), "a quiet, thin tink when nothing chips off")


func test_the_same_sound_is_limited() -> void:
	var def: SoundDefinition = Sfx.sound(&"coins")
	Sfx._last_msec.erase(&"coins")
	check(Sfx.flat(_node, &"coins") != null, "plays")
	check(Sfx.flat(_node, &"coins") == null, "not twice at the same moment")
	for i: int in def.max_voices + 3:
		Sfx._last_msec.erase(&"coins")
		Sfx.flat(_node, &"coins")
	check(_node.get_child_count() <= def.max_voices, "at most %d at once" % def.max_voices)


func test_far_away_is_silent() -> void:
	var camera: Camera3D = Camera3D.new()
	_node.add_child(camera)
	camera.current = true
	check(Sfx.at(_node, &"step_snow", Vector3(500.0, 0.0, 0.0)) == null, "a step 500 m away makes nothing")
	check(Sfx.at(_node, &"step_snow", Vector3(2.0, 0.0, 0.0)) != null, "a step beside you plays")


func test_loops_stop_when_nobody_holds_them() -> void:
	var camera: Camera3D = Camera3D.new()
	_node.add_child(camera)
	camera.current = true
	var loops: SoundLoops = SoundLoops.new()
	_node.add_child(loops)
	loops.set_process(false)  # stepped by hand
	for i: int in 15:
		loops.hold("m%d" % i, &"robot", Vector3(float(i), 0.0, 0.0), 0.5)
	loops._process(0.1)
	check_eq(loops.playing().size(), AudioConfig.shared().max_loops, "only the nearest play")
	for i: int in 40:
		loops._process(0.1)
	check(loops.playing().is_empty() and loops._held.is_empty(), "all faded out and gone")


func test_wind_gives_way_to_the_pit() -> void:
	var config: AudioConfig = AudioConfig.shared()
	check(Ambience.shares(0.0, 0.0, config).is_equal_approx(Vector3(1, 0, 0)), "day at the top: day wind only")
	check(Ambience.shares(0.0, 1.0, config).is_equal_approx(Vector3(0, 1, 0)), "night at the top: night wind only")
	check(Ambience.shares(30.0, 0.0, config).is_equal_approx(Vector3(0, 0, 1)), "deep down: only the pit's air")


func test_volume_sliders_move_their_own_bus() -> void:
	var settings: GameSettings = GameSettings.new()
	settings.volume = 1.0
	settings.effects_volume = 0.5
	settings.ambience_volume = 0.0
	settings.apply_audio()
	check_near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Effects")), linear_to_db(0.5), 0.01, "effects at half")
	check_near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Interface")), linear_to_db(0.5), 0.01, "menus follow effects")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Ambience")), "wind off")
	check(not AudioServer.is_bus_mute(0), "the rest is still on")


func test_every_button_clicks() -> void:
	var menus: InterfaceSounds = InterfaceSounds.new()
	_node.add_child(menus)
	var button: Button = Button.new()
	_node.add_child(button)
	var before: int = Sfx.counts.get(&"click", 0)
	Sfx._last_msec.erase(&"click")
	button.pressed.emit()
	check_eq(Sfx.counts.get(&"click", 0), before + 1, "a button added later clicks too")


## The licence of the ice recordings (CC BY) needs their makers named in the game.
func test_the_title_screen_credits_the_ice_recordings() -> void:
	var title: TitleScreen = TitleScreen.new()
	tree.root.add_child(title)
	await wait_frames(1)
	var text: String = ""
	for label: Node in title.find_children("*", "Label", true, false):
		text += (label as Label).text + "\n"
	for needed: String in ["dheming", "InspectorJ", "Angel_Perez_Grandi", "Benboncan", "Creative Commons Attribution"]:
		check(text.contains(needed), "%s is credited" % needed)
	title.queue_free()
	await wait_frames(1)
