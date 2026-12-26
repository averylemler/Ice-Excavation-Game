extends TestCase
## What release builds switch off (cheat console, F3 overlay) must stay safe
## to ask questions (BUGS B-062).


func test_switched_off_console_never_opens_but_still_answers() -> void:
	var console: CheatConsole = CheatConsole.new()
	tree.root.add_child(console)
	console.switch_off()
	await _press(InputActions.DEBUG_CONSOLE)
	check(is_instance_valid(console) and not console.is_open(), "still there, still closed")
	Log.info(&"debug", "a line after switching off")
	console.register(&"later", "added after switching off", func(_a: PackedStringArray) -> String: return "")
	console.queue_free()
	await wait_frames(1)


func test_switched_off_overlay_never_opens_but_takes_panels() -> void:
	var overlay: DebugOverlay = DebugOverlay.new()
	tree.root.add_child(overlay)
	overlay.switch_off()
	await _press(InputActions.DEBUG_OVERLAY)
	check(is_instance_valid(overlay) and not overlay.visible, "still there, still closed")
	overlay.register_panel("Later", func() -> PackedStringArray: return PackedStringArray())
	overlay.queue_free()
	await wait_frames(1)


func _press(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await wait_frames(2)
