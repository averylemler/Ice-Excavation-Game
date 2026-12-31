class_name PitHud
extends CanvasLayer
## Open pit status card in the top-left corner: how deep you are, which layer
## you're in and which tool it needs, finds freed and letters received. Other
## cards for that corner (the next goal) stack under it (add_card).
## READ-ONLY: reads the player's position and service state a few times a second.

const REFRESH_SECONDS: float = 0.25

var _label: Label = Label.new()
var _counts: Label = Label.new()
var _cards: VBoxContainer = VBoxContainer.new()  # this card, then the next goal
var _player: PlayerController = null
var _terrain: PitTerrain = null
var _wait: float = 0.0


func _ready() -> void:
	layer = 10
	var style: UiStyleConfig = UiStyle.config()
	var card: PanelContainer = UiStyle.card(12)
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_cards.position = Vector2(16, 16)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.add_theme_constant_override("separation", 8)
	add_child(_cards)
	_cards.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.add_child(UiStyle.icon_rect("depth"))
	top.add_child(UiStyle.text(_label, style.text_size, style.ice_blue, true))
	column.add_child(top)
	column.add_child(UiStyle.text(_counts, style.small_size, style.white))


## Starts showing status for this player in this pit. Called by the level.
func bind(player: PlayerController, terrain: PitTerrain) -> void:
	_player = player
	_terrain = terrain


## Puts a card (the next goal) under this one.
func add_card(card: Control) -> void:
	_cards.add_child(card)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not is_instance_valid(_player) or _terrain == null or GameSession.pit == null:
		return
	_wait = REFRESH_SECONDS
	var config: PitConfig = GameSession.pit.config
	var feet: Vector3 = _terrain.to_local(_player.global_position)
	var depth: float = maxf(0.0, config.depth() - feet.y)
	var where: String = "On the surface"
	var needs: String = ""
	if depth > 0.2:
		var layer: PitLayer = config.layers[config.layer_index_at(feet.y)]
		var tool: ToolDefinition = ToolCatalog.get_tier(layer.min_tool_tier)
		where = "%.1f m deep  ·  %s" % [depth, layer.display_name]
		needs = "Needs a %s or better\n" % (tool.display_name if tool != null else "?")
	_label.text = where
	_counts.text = "%sFinds %d / %d   ·   Letters %d" % [needs, GameSession.specimen.freed_count(),
		GameSession.specimen.finds.size(), GameSession.rumors.delivered.size()]
