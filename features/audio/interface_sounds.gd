class_name InterfaceSounds
extends Node
## A soft click for every button, switch and tab on screen, found as they
## are added, so no menu has to think about sound. One in each level.
## Must NOT react to what a button does.


func _ready() -> void:
	for node: Node in get_tree().root.find_children("*", "Control", true, false):
		_listen(node)
	get_tree().node_added.connect(_listen)


## A menu opened (true) or closed: a rustle of paper when it opens.
func on_menu_toggled(is_open: bool) -> void:
	if is_open:
		Sfx.flat(self, &"open")


func _listen(node: Node) -> void:
	var button: BaseButton = node as BaseButton
	if button != null and not button.pressed.is_connected(_on_pressed):
		button.pressed.connect(_on_pressed.bind(button))
	var tabs: TabContainer = node as TabContainer
	if tabs != null and not tabs.tab_clicked.is_connected(_on_tab):
		tabs.tab_clicked.connect(_on_tab)


func _on_pressed(button: BaseButton) -> void:
	Sfx.flat(self, &"toggle" if button.toggle_mode else &"click")


func _on_tab(_index: int) -> void:
	Sfx.flat(self, &"tab")
