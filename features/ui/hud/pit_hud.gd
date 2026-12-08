class_name PitHud
extends CanvasLayer
## Open pit status line under the controls help: how deep you are, which layer
## you're in and which tool it needs, finds freed and letters received.
## READ-ONLY: reads the player's position and service state a few times a second.

const REFRESH_SECONDS: float = 0.25

var _label: Label = Label.new()
var _player: PlayerController = null
var _terrain: PitTerrain = null
var _wait: float = 0.0


func _ready() -> void:
	layer = 10
	_label.position = Vector2(16, 40)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(0.8, 0.93, 1.0))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)


## Starts showing status for this player in this pit. Called by the level.
func bind(player: PlayerController, terrain: PitTerrain) -> void:
	_player = player
	_terrain = terrain


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not is_instance_valid(_player) or _terrain == null or not GameSession.is_pit():
		return
	_wait = REFRESH_SECONDS
	var config: PitConfig = GameSession.pit.config
	var feet: Vector3 = _terrain.to_local(_player.global_position)
	var depth: float = maxf(0.0, config.depth() - feet.y)
	var where: String = "On the surface"
	if depth > 0.2:
		var layer: PitLayer = config.layers[config.layer_index_at(feet.y)]
		var tool: ToolDefinition = ToolCatalog.get_tier(layer.min_tool_tier)
		where = "Depth %.1f m  -  %s (%s or better)" % [depth, layer.display_name,
			tool.display_name if tool != null else "?"]
	_label.text = "%s     Finds in this pit %d / %d     Letters %d (Tab)" % [where, GameSession.specimen.freed_count(),
		GameSession.specimen.finds.size(), GameSession.rumors.delivered.size()]
