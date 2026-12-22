extends TestCase
## Player settings: saved on this PC, applied to the graphics, and the title
## screen offers Play / Settings / Exit.

const TEST_PATH: String = "user://test_settings.cfg"

var _old_path: String = ""


func before_each() -> void:
	_old_path = GameSettings.path
	GameSettings.path = TEST_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	GameSettings.path = _old_path


func test_values_are_saved_and_loaded() -> void:
	var a: GameSettings = GameSettings.new()
	a.load_file()
	check_eq(a.quality, GameSettings.CONFIG.default_quality, "first start uses the default graphics")
	a.set_volume(0.3)
	a.set_sensitivity(2.0)
	a.set_quality(0)
	var b: GameSettings = GameSettings.new()
	b.load_file()
	check_near(b.volume, 0.3, 0.001, "volume kept")
	check_near(b.sensitivity, 2.0, 0.001, "sensitivity kept")
	check_eq(b.quality, 0, "graphics level kept")
	b.set_sensitivity(99.0)
	check_near(b.sensitivity, GameSettings.CONFIG.sensitivity_range.y, 0.001, "sensitivity clamped")


func test_graphics_levels_apply() -> void:
	var s: GameSettings = GameSettings.new()
	var env: Environment = Environment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var viewport: SubViewport = SubViewport.new()
	tree.root.add_child(viewport)
	s.quality = 0
	s.apply_graphics(viewport, env, sun)
	check(not sun.shadow_enabled and not env.ssao_enabled, "Low: no shadows, no SSAO")
	check(viewport.scaling_3d_scale < 1.0, "Low: lower render resolution")
	s.quality = GameSettings.CONFIG.presets.size() - 1
	s.apply_graphics(viewport, env, sun)
	check(sun.shadow_enabled and env.ssao_enabled, "High: shadows and SSAO")
	check_near(viewport.scaling_3d_scale, 1.0, 0.001, "High: full resolution")
	viewport.queue_free()
	sun.free()


func test_title_screen_buttons() -> void:
	var title: TitleScreen = (load("res://levels/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
	tree.root.add_child(title)
	await wait_frames(2)
	var texts: PackedStringArray = PackedStringArray()
	for node: Node in title.find_children("*", "Button", true, false):
		texts.append((node as Button).text)
	check(texts.has("Settings") and texts.has("Exit"), "Settings and Exit (%s)" % ", ".join(texts))
	check(texts.has("Play") or texts.has("Continue your pit"), "Play or Continue")
	for size: PitSize in TitleScreen.PIT_CONFIG.sizes:
		check(texts.has(size.display_name), "a %s pit can be picked" % size.display_name)
	title.queue_free()
	await wait_frames(1)


func test_control_tips_can_be_turned_off_and_stay_off() -> void:
	var settings: GameSettings = GameSettings.new()
	settings.load_file()
	check(settings.control_tips, "tips show for a new player")
	settings.set_control_tips(false)
	var again: GameSettings = GameSettings.new()
	again.load_file()
	check(not again.control_tips, "off is remembered on this PC")
