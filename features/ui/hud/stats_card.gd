class_name StatsCard
extends PanelContainer
## Top-right card (Avery's UI pass): money with a coin icon, the pack with a
## backpack icon and a fill bar, and, only while a find is uncovered, the
## find's name, how much is uncovered and its condition. Created by Hud, which
## feeds it the numbers. READ-ONLY: shows what it is given.

var _money: Label = null
var _pack: Label = null
var _pack_bar: ProgressBar = ProgressBar.new()
var _find_box: VBoxContainer = VBoxContainer.new()
var _find_name: Label = null
var _exposure: Label = null
var _condition: Label = null


func _ready() -> void:
	var style: UiStyleConfig = UiStyle.config()
	add_theme_stylebox_override("panel", UiStyle.panel_box(style.panel, style.panel_border, 14))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(270, 0)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_money = UiStyle.new_label("$0", style.money_size, style.green, true)
	column.add_child(_row("coin", _money))
	_pack = UiStyle.new_label("Pack", style.text_size, style.white)
	column.add_child(_row("pack", _pack))
	_pack_bar.custom_minimum_size = Vector2(0, 12)
	_pack_bar.show_percentage = false
	_pack_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_pack_bar)
	_find_box.add_theme_constant_override("separation", 2)
	column.add_child(_find_box)
	_find_box.add_child(HSeparator.new())
	_find_name = UiStyle.new_label("", style.text_size + 2, style.ice_blue, true)
	_find_box.add_child(_row("find", _find_name))
	_exposure = UiStyle.new_label("", style.small_size, style.white)
	_find_box.add_child(_exposure)
	_condition = UiStyle.new_label("", style.small_size, style.cream)
	_find_box.add_child(_condition)
	_find_box.visible = false


## Shows the team's money (already formatted, e.g. "$1,234").
func set_money(text: String) -> void:
	_money.text = text


## Shows the pack: `litres` of `capacity`.
func set_pack(litres: float, capacity: float) -> void:
	_pack.text = "Pack  %s" % IceWeight.of(litres, capacity)
	_pack_bar.max_value = maxf(capacity, 1.0)
	_pack_bar.value = litres
	var full: bool = capacity > 0.0 and litres >= capacity - 0.01
	_pack_bar.modulate = UiStyle.config().warning if full else Color.WHITE
	if full:
		_pack.text += "  FULL"


## Shows the uncovered find, or hides that part when `find_name` is "".
func set_find(find_name: String, uncovered: float, condition: float, low: bool) -> void:
	_find_box.visible = find_name != ""
	if find_name == "":
		return
	var style: UiStyleConfig = UiStyle.config()
	_find_name.text = find_name
	_exposure.text = "Uncovered  %.0f %%" % uncovered
	_condition.text = "Condition  %.0f %%%s" % [condition, "  careful!" if low else ""]
	_condition.add_theme_color_override("font_color", style.warning if low else style.cream)


func _row(icon: String, label: Label) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size: int = UiStyle.config().icon_size + (8 if icon == "coin" else 0)
	row.add_child(UiStyle.icon_rect(icon, size))
	row.add_child(label)
	return row
