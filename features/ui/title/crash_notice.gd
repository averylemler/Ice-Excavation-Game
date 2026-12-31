class_name CrashNotice
extends PanelContainer
## Card on the title screen after a crash: says where the report is, with a
## button that opens the folder. Only shown when CrashReports wrote one.


func _ready() -> void:
	visible = CrashReports.new_report != ""
	custom_minimum_size = Vector2(560, 0)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var text: Label = Label.new()
	text.text = "The game stopped unexpectedly last time. %sA report was written to %s. Nothing was sent; you choose whether to share it." \
			% ["Your last save is still there. " if SaveService.has_save() else "", CrashReports.new_report.get_file()]
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	_button(row, "Open the folder with the report", CrashReports.open_folder)
	_button(row, "OK", func() -> void:
		CrashReports.new_report = ""  # not again when coming back from a pit
		hide())


func _button(row: HBoxContainer, text: String, action: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	row.add_child(button)
