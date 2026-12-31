class_name CheatConsole
extends CanvasLayer
## The ~ console. Systems register their own cheats (see each feature's
## *_cheats.gd); this file only parses input and shows output.
## Type `help` to list commands. Switched off in release builds.

## Emitted when the console opens/closes (the level pauses player input).
signal toggled(is_open: bool)

var _commands: Dictionary[String, Dictionary] = {}  # name -> {"help", "run"}
var _panel: PanelContainer = PanelContainer.new()
var _output: RichTextLabel = RichTextLabel.new()
var _line_edit: LineEdit = LineEdit.new()


func _ready() -> void:
	layer = 60
	_build_ui()
	_panel.visible = false
	register(&"help", "List all commands", _cmd_help)
	register(&"log", "log <category> on|off", _cmd_log)
	Log.line_logged.connect(_print_line)
	if not OS.is_debug_build():
		switch_off()


## Makes the console impossible to open (release builds). It stays in the level:
## other systems still ask it things, and asking a freed node crashes the game
## in a release build (BUGS B-062).
func switch_off() -> void:
	set_process_input(false)
	Log.line_logged.disconnect(_print_line)


## Adds a command. `run` receives the arguments (PackedStringArray) and returns
## a String to print.
func register(command: StringName, help: String, run: Callable) -> void:
	_commands[String(command)] = {"help": help, "run": run}


## Runs a command line as if typed. Returns the printed result.
func execute(line: String) -> String:
	var parts: PackedStringArray = line.strip_edges().split(" ", false)
	if parts.is_empty():
		return ""
	var entry: Dictionary = _commands.get(parts[0], {})
	if entry.is_empty():
		return "Unknown command '%s'. Type help." % parts[0]
	var run: Callable = entry["run"]
	var result: String = run.call(parts.slice(1))
	Log.info(&"debug", "> %s : %s" % [line, result])
	return result


## True while the console is open.
func is_open() -> bool:
	return _panel.visible


func _input(event: InputEvent) -> void:
	# _input (not _unhandled_input) so the ~ key never reaches the text box.
	var close_key: bool = _panel.visible and event.is_action_pressed(InputActions.TOGGLE_MOUSE)
	if event.is_action_pressed(InputActions.DEBUG_CONSOLE) or close_key:
		_set_open(not _panel.visible)
		get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	_panel.visible = open
	if open:
		_line_edit.clear()
		_line_edit.grab_focus.call_deferred()
	toggled.emit(open)


func _on_submitted(line: String) -> void:
	_line_edit.clear()
	if line.strip_edges().is_empty():
		return
	_print_line("> " + line)
	_print_line(execute(line))


func _print_line(text: String) -> void:
	_output.append_text(text + "\n")


func _cmd_help(_args: PackedStringArray) -> String:
	var names: Array[String] = _commands.keys()
	names.sort()
	var lines: PackedStringArray = PackedStringArray()
	for n: String in names:
		lines.append("%s - %s" % [n, _commands[n]["help"]])
	return "\n".join(lines)


func _cmd_log(args: PackedStringArray) -> String:
	if args.size() < 2:
		return "usage: log <category> on|off"
	Log.set_category_enabled(StringName(args[0]), args[1] == "on")
	return "log %s %s" % [args[0], args[1]]


func _build_ui() -> void:
	_panel.anchor_right = 1.0
	_panel.offset_bottom = 320
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.04, 0.08, 0.88)
	style.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", style)
	var box: VBoxContainer = VBoxContainer.new()
	_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_output.scroll_following = true
	_output.add_theme_font_size_override("normal_font_size", 13)
	_line_edit.placeholder_text = "type a command, e.g. help"
	_line_edit.text_submitted.connect(_on_submitted)
	box.add_child(_output)
	box.add_child(_line_edit)
	_panel.add_child(box)
	add_child(_panel)
