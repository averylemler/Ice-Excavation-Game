class_name PitSiteSawing
extends Node
## Wires saw lines and ice blocks into the pit level: makes the SawService
## and IceBlockService (under Services, so their RPC paths match on every
## PC), registers them with GameSession, shows every loose block
## (IceBlockView, in pit space under the PitTerrain), gives the local player
## a SawDrawer, clears the blocks for a new pit and registers the "Saw"
## debug panel and cheats. Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules (they live in the services).

const CONFIG: SawConfig = preload("res://data/sawing/saw_config.tres")

var saws: SawService = SawService.new()
var blocks: IceBlockService = IceBlockService.new()
var drawer: SawDrawer = null

var _terrain: PitTerrain = null
var _views: Dictionary[int, IceBlockView] = {}
var _root: Node3D = Node3D.new()
var _player: PlayerController = null
var _show_message: Callable = Callable()


## Makes the services under `services` and follows them. show_message: the HUD line.
func setup(services: Node, terrain: PitTerrain, pit: PitService, show_message: Callable) -> void:
	name = "Sawing"
	_terrain = terrain
	blocks.name = "IceBlockService"
	blocks.config = CONFIG
	services.add_child(blocks)
	saws.name = "SawService"
	saws.config = CONFIG
	services.add_child(saws)
	GameSession.blocks = blocks
	GameSession.saws = saws
	blocks.setup(terrain)
	saws.setup(terrain, blocks)
	_root.name = "IceBlocks"
	terrain.add_child(_root)  # pit space
	blocks.block_added.connect(_show)
	blocks.block_moved.connect(_show)
	blocks.block_removed.connect(func(id: int) -> void:
		if _views.has(id):
			_views[id].queue_free()
			_views.erase(id))
	pit.pit_started.connect(func(_seed: int, _fresh: bool) -> void: blocks.reset_for_new_pit())
	_show_message = show_message


## The local player spawned: give it the saw's line drawing.
func set_player(player: PlayerController) -> void:
	_player = player
	drawer = SawDrawer.new()
	drawer.name = "SawDrawer"
	player.add_child(drawer)
	drawer.bind(saws, player)
	drawer.message.connect(func(text: String) -> void:
		if _show_message.is_valid():
			_show_message.call(text))


## The "Saw" debug panel and the saw cheats.
func register_debug(overlay: DebugOverlay, console: CheatConsole) -> void:
	overlay.register_panel("Saw", func() -> PackedStringArray:
		var lines: PackedStringArray = saws.debug_lines()
		if is_instance_valid(drawer):
			lines.append_array(drawer.debug_lines())
		return lines)
	SawCheats.register(console, saws, func() -> PlayerController:
		return _player if is_instance_valid(_player) else null)



func _show(block: IceBlock) -> void:
	var view: IceBlockView = _views.get(block.id, null)
	if view == null:
		view = IceBlockView.new()
		_views[block.id] = view
		_root.add_child(view)
	view.show_block(blocks, block, _terrain.material)
