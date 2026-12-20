class_name TechDetailPanel
extends PanelContainer
## The right side of the tech tree: the picked upgrade's name, category,
## price, what it does, what it needs, and the Buy button. Tools also show
## the deepest layer they cut and how gentle they are near finds.
## READ-ONLY: Buy calls UpgradeService.request_buy().

var _def: UpgradeDefinition = null
var _name: Label = Label.new()
var _where: Label = Label.new()
var _price: Label = Label.new()
var _info: Label = Label.new()
var _needs: Label = Label.new()
var _buy: Button = Button.new()


func _ready() -> void:
	add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.config().panel, UiStyle.config().panel_border, 14))
	custom_minimum_size = Vector2(300, 0)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	UiStyle.text(_name, 24, UiStyle.config().cream, true, 0)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_name)
	UiStyle.text(_where, 14, UiStyle.config().muted, false, 0)
	box.add_child(_where)
	UiStyle.text(_price, 20, UiStyle.config().white, true, 0)
	box.add_child(_price)
	UiStyle.text(_info, 16, UiStyle.config().white, false, 0)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_info)
	UiStyle.text(_needs, 15, UiStyle.config().warning, false, 0)
	_needs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_needs)
	_buy.custom_minimum_size = Vector2(0, 46)
	_buy.pressed.connect(func() -> void:
		if _def != null:
			GameSession.upgrades.request_buy(_def.id))
	box.add_child(_buy)
	add_child(box)
	show_upgrade(null)


## The upgrade shown (null = nothing picked).
func get_upgrade() -> UpgradeDefinition:
	return _def


## Shows `def`, or a hint when null.
func show_upgrade(def: UpgradeDefinition) -> void:
	_def = def
	if def == null:
		_name.text = "Pick an upgrade"
		_where.text = ""
		_price.text = ""
		_info.text = "Click a card in the tree to see what it does."
		_needs.text = ""
		_buy.visible = false
		return
	var up: UpgradeService = GameSession.upgrades
	_name.text = def.display_name
	_where.text = _category_name(def)
	_price.text = Format.money(def.cost)
	_info.text = def.description + _tool_text(def)
	_needs.text = _needs_text(def)
	_buy.visible = not up.is_owned(def.id)
	var state: TechNodeCard.State = TechTreeView.state_of(def)
	_buy.disabled = state != TechNodeCard.State.READY
	_buy.text = "Buy" if state != TechNodeCard.State.SHORT else "Not enough money"
	if up.is_owned(def.id):
		_price.text = "Owned"


func _category_name(def: UpgradeDefinition) -> String:
	for category: TechCategory in GameSession.upgrades.tech_tree.categories:
		if category.id == def.category:
			return category.display_name + ("  ·  " + def.branch if def.branch != "" else "")
	return ""


func _needs_text(def: UpgradeDefinition) -> String:
	var up: UpgradeService = GameSession.upgrades
	var lines: PackedStringArray = PackedStringArray()
	if def.requires != &"" and not up.is_owned(def.requires):
		var needs: UpgradeDefinition = up.get_definition(def.requires)
		var name: String = needs.display_name if needs != null else String(def.requires)
		var other: String = ""
		if needs != null and needs.category != def.category:
			other = " (in %s)" % _category_name(needs).get_slice("  ·  ", 0)
		lines.append("Needs %s first%s." % [name, other])
	if not up.depth_allows(def):
		lines.append("Unlocks when you dig %.0f m deep." % def.min_depth)
	return "\n".join(lines)


# Tools: the deepest layer they cut and how safe they are next to a find, so
# the trade-off (fast tools hurt finds) shows before buying.
func _tool_text(def: UpgradeDefinition) -> String:
	if def.unlocks_tool == &"":
		return ""
	var tool: ToolDefinition = ToolCatalog.get_tool(def.unlocks_tool)
	if tool == null:
		return ""
	var deepest: String = ""
	if GameSession.pit != null:
		for layer: PitLayer in GameSession.pit.config.layers:
			if layer.min_tool_tier <= tool.tier:
				deepest = layer.display_name
	var cuts: String = ("\nCuts down to %s." % deepest) if deepest != "" else ""
	return "\n%s%s" % [cuts, "\n" + tool.find_safety()]
