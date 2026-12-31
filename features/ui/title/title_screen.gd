class_name TitleScreen
extends Control
## The first screen: Play (continue the saved pit, or a new pit of a chosen
## size), Co-op (host, or join a friend by address), older saves, Settings,
## Credits and Exit; after a crash also a card about it. Starts the pit level
## through PitLaunch.
## READ-ONLY: changes no game state itself.

const PIT_CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")

var _menu: VBoxContainer = VBoxContainer.new()
var _sizes: VBoxContainer = VBoxContainer.new()
var _settings: VBoxContainer = VBoxContainer.new()
var _coop: VBoxContainer = VBoxContainer.new()
var _backups: BackupList = BackupList.new()
var _credits: VBoxContainer = VBoxContainer.new()
var _address: LineEdit = LineEdit.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameSettings.current()  # applies the saved volume
	_background()
	add_child(Ambience.new())
	add_child(InterfaceSounds.new())
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	center.add_child(column)
	var title: Label = Label.new()
	title.text = "ICE EXCAVATION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiStyle.config().title_font)
	title.add_theme_color_override("font_color", UiStyle.config().cream)
	title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.12, 0.2))
	title.add_theme_constant_override("outline_size", 12)
	column.add_child(title)
	var sub: Label = Label.new()
	sub.text = "Dig out what the ice has kept."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	sub.modulate = Color(1, 1, 1, 0.75)
	column.add_child(sub)
	column.add_child(CrashNotice.new())
	for box: VBoxContainer in [_menu, _sizes, _settings, _coop, _backups, _credits]:
		box.add_theme_constant_override("separation", 10)
		box.custom_minimum_size = Vector2(420, 0)
		column.add_child(box)
	_build_menu()
	_build_sizes()
	_build_coop()
	var settings_panel: SettingsPanel = SettingsPanel.new()
	settings_panel.custom_minimum_size = Vector2(0, 480)  # scrolls past this
	_settings.add_child(settings_panel)
	_button(_settings, "Open the saves and logs folder", CrashReports.open_folder)
	_button(_settings, "Back", _show.bind(_menu))
	_button(_backups, "Back", _show.bind(_menu))
	_backups.restored.connect(start.bind(-1))
	_add_version()
	_credits.add_child(CreditsPanel.new())
	_button(_credits, "Back", _show.bind(_menu))
	_show(_menu)


## True if Continue is offered (a saved pit exists).
func can_continue() -> bool:
	return SaveService.has_save()


## Starts the pit level: size -1 continues the saved pit. `coop` = "" (alone),
## "host", or a friend's address to join once the pit is up.
func start(size: int, coop: String = "") -> void:
	PitLaunch.new_pit_size = size
	PitLaunch.coop_request = coop
	get_tree().change_scene_to_file(PitLaunch.PIT_SCENE)


func _build_menu() -> void:
	if can_continue():
		_button(_menu, "Continue your pit", start.bind(-1))
		_button(_menu, "New pit", _show.bind(_sizes))
	else:
		_button(_menu, "Play", _show.bind(_sizes))
	_button(_menu, "Co-op with a friend", _show.bind(_coop))
	if SaveService.has_backups():
		_button(_menu, "Go back to an older save", func() -> void:
			_backups.refresh()
			_show(_backups))
	_button(_menu, "Settings", _show.bind(_settings))
	_button(_menu, "Credits", _show.bind(_credits))
	_button(_menu, "Exit", func() -> void: get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST))


func _build_sizes() -> void:
	var head: Label = Label.new()
	head.text = "Pick a pit size" + ("  (starting one replaces your saved pit)" if can_continue() else "")
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sizes.add_child(head)
	for i: int in PIT_CONFIG.sizes.size():
		var size: PitSize = PIT_CONFIG.sizes[i]
		_button(_sizes, size.display_name, start.bind(i))
		var blurb: Label = Label.new()
		blurb.text = size.blurb
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		blurb.modulate = Color(1, 1, 1, 0.7)
		_sizes.add_child(blurb)
	_button(_sizes, "Back", _show.bind(_menu))


# Host (co-op is always a Large pit, Avery) or join a friend by address.
func _build_coop() -> void:
	var large: int = PIT_CONFIG.coop_size
	var large_name: String = PIT_CONFIG.sizes[large].display_name
	_note(_coop, "Host: your friend joins your pit. Co-op uses a %s pit." % large_name)
	if SaveService.saved_pit_size() == large:
		_button(_coop, "Host your saved %s pit" % large_name, start.bind(-1, "host"))
	_button(_coop, "Host a new %s pit%s" % [large_name, " (replaces your saved pit)" if can_continue() else ""],
			start.bind(large, "host"))
	_note(_coop, "Join: type the host's address (the host sees it after pressing Host).")
	_address.placeholder_text = "e.g. 192.168.1.20, or 100.x.x.x with Tailscale"
	_address.custom_minimum_size = Vector2(0, 44)
	_address.add_theme_font_size_override("font_size", 20)
	_coop.add_child(_address)
	_button(_coop, "Join", func() -> void:
		if _address.text.strip_edges() != "":
			start(-1, _address.text.strip_edges()))
	_note(_coop, "Your own saved pit is kept; you go back to it when you leave. Game version code: %s" % CoopService.content_fingerprint())
	_button(_coop, "Back", _show.bind(_menu))


func _note(parent: Control, text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(1, 1, 1, 0.8)
	parent.add_child(label)


func _show(box: VBoxContainer) -> void:
	for b: VBoxContainer in [_menu, _sizes, _settings, _coop, _backups, _credits]:
		b.visible = b == box


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


# The version in the corner, so a player can say which one they have.
func _add_version() -> void:
	var version: Label = Label.new()
	version.text = "Version %s" % ProjectSettings.get_setting("application/config/version", "dev")
	version.modulate = Color(1, 1, 1, 0.6)
	add_child(version)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)


func _background() -> void:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(0.55, 0.75, 0.9))
	gradient.set_color(1, Color(0.06, 0.16, 0.3))
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	var bg: TextureRect = TextureRect.new()
	bg.texture = tex
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
