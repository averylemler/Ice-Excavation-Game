class_name TechTreeView
extends Control
## The tree of one tech tree category (Avery: upgrades as a tech tree, not a
## list): a card per upgrade, laid out by TechTreeLayout, with a line from
## each upgrade to the ones it unlocks. Paths of a category (Automation's
## Bears and Robots) get their own rows under a header. Sits in a
## ScrollContainer in ShopPanel.
## READ-ONLY: reads UpgradeService; picking a card emits card_selected.

## The player picked a card.
signal card_selected(def: UpgradeDefinition)

var _layout: TechTreeLayout = null
var _category: TechCategory = null
var _cards: Dictionary[StringName, TechNodeCard] = {}
var _group: ButtonGroup = ButtonGroup.new()


## Shows `category`, with `selected_id` picked (if it is in this category).
func show_category(category: TechCategory, selected_id: StringName) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_cards.clear()
	_category = category
	var up: UpgradeService = GameSession.upgrades
	var config: TechTreeConfig = up.tech_tree
	_layout = TechTreeLayout.build(up.get_category_definitions(category.id), category.branches)
	for row: int in _layout.headers:
		var header: Label = UiStyle.new_label(_layout.headers[row], 19, category.color, true)
		header.add_theme_constant_override("outline_size", 0)
		header.position = _layout.card_position(Vector2i(0, row), config) + Vector2(2, 2)
		add_child(header)
	for id: StringName in _layout.cells:
		var def: UpgradeDefinition = up.get_definition(id)
		var card: TechNodeCard = TechNodeCard.new()
		card.setup(def, state_of(def), status_text(def), category.color, config)
		card.position = _layout.card_position(_layout.cells[id], config)
		card.button_group = _group
		card.button_pressed = id == selected_id
		card.pressed.connect(func() -> void: card_selected.emit(def))
		add_child(card)
		_cards[id] = card
	custom_minimum_size = _layout.pixel_size(config) + Vector2(12, 12)
	queue_redraw()


## The card for upgrade `id`, or null (tools and tests use it).
func get_card(id: StringName) -> TechNodeCard:
	return _cards.get(id, null)


## The first upgrade worth looking at in this category: one you can buy now,
## else the cheapest not owned, else the first. Null if the category is empty.
func first_interesting() -> UpgradeDefinition:
	if _category == null:
		return null
	var defs: Array[UpgradeDefinition] = GameSession.upgrades.get_category_definitions(_category.id)
	for wanted: TechNodeCard.State in [TechNodeCard.State.READY, TechNodeCard.State.SHORT, TechNodeCard.State.LOCKED]:
		for def: UpgradeDefinition in defs:
			if state_of(def) == wanted:
				return def
	return defs[0] if not defs.is_empty() else null


## Owned, can buy (with money), short of money, or locked (needs another
## upgrade first or a deeper dig).
static func state_of(def: UpgradeDefinition) -> TechNodeCard.State:
	var up: UpgradeService = GameSession.upgrades
	if up.is_owned(def.id):
		return TechNodeCard.State.OWNED
	if not up.can_unlock(def):
		return TechNodeCard.State.LOCKED
	return TechNodeCard.State.READY if GameSession.economy.get_money() >= def.cost else TechNodeCard.State.SHORT


## The card's second line: "Owned", the price, "Needs <upgrade>" or "Dig 12 m".
static func status_text(def: UpgradeDefinition) -> String:
	var up: UpgradeService = GameSession.upgrades
	if up.is_owned(def.id):
		return "Owned"
	if def.requires != &"" and not up.is_owned(def.requires):
		var needs: UpgradeDefinition = up.get_definition(def.requires)
		return "Needs %s" % (needs.display_name if needs != null else String(def.requires))
	if not up.depth_allows(def):
		return "Dig %.0f m deep" % def.min_depth
	return Format.money(def.cost)


func _draw() -> void:
	if _layout == null:
		return
	var config: TechTreeConfig = GameSession.upgrades.tech_tree
	var half: Vector2 = Vector2(0.0, config.card_size.y * 0.5)
	for link: PackedStringArray in _layout.links:
		var parent: StringName = StringName(link[0])
		var child: StringName = StringName(link[1])
		var from: Vector2 = _layout.card_position(_layout.cells[parent], config) + Vector2(config.card_size.x, 0.0) + half
		var to: Vector2 = _layout.card_position(_layout.cells[child], config) + half
		var mid_x: float = from.x + config.column_gap * 0.5
		var owned: bool = GameSession.upgrades.is_owned(parent)
		var color: Color = _category.color if owned else config.locked_line
		draw_polyline(PackedVector2Array([from, Vector2(mid_x, from.y), Vector2(mid_x, to.y), to]),
				color, config.line_width, true)
