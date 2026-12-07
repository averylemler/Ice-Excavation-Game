extends Node3D
## The dig site. Assembles the features and wires them together ("call down,
## signal up": this level is the parent that connects siblings).
## Startup order (see _ready): register services -> build level 1 -> load save
## (may switch level) -> debug tools -> UI -> players.
## When ProgressionService announces a level, _build_level() swaps the
## specimen, rebuilds the ice and moves the crate, shop and players.
## Must NOT contain gameplay rules; those live in the services.

## Distance (m) from the block's side to the sell crate and shop table.
const STATION_GAP: float = 1.8
## Distance (m) from the block's front to where players stand at the start.
const SPAWN_GAP: float = 2.2

@onready var _ice: IceService = %IceService
@onready var _specimen_service: SpecimenService = %SpecimenService
@onready var _inventory: InventoryService = %InventoryService
@onready var _economy: EconomyService = %EconomyService
@onready var _upgrades: UpgradeService = %UpgradeService
@onready var _progression: ProgressionService = %ProgressionService
@onready var _coop: CoopService = %CoopService
@onready var _block: IceBlock = %IceBlock
@onready var _sell_crate: Node3D = %SellCrate
@onready var _shop_table: Interactable = %ShopTable
@onready var _spawn_point: Node3D = %SpawnPoint
@onready var _spawner: PlayerSpawner = %PlayerSpawner
@onready var _hud: Hud = %Hud
@onready var _shop: ShopPanel = %ShopPanel
@onready var _dig_menu: DigMenu = %DigMenu
@onready var _overlay: DebugOverlay = %DebugOverlay
@onready var _console: CheatConsole = %CheatConsole

var _specimen: Specimen = null
var _player: PlayerController = null


func _ready() -> void:
	GameSession.begin(_ice, _specimen_service, _inventory, _economy, _upgrades, _progression)
	_specimen_service.setup(_ice)
	_progression.setup(_specimen_service)
	_progression.level_started.connect(_on_level_started)
	_build_level(_progression.current_definition())
	if Net.is_host():
		SaveService.load_into_session()
	_register_debug()
	_hud.bind_services()
	_shop.bind_services()
	_dig_menu.bind_services()
	_shop_table.interacted.connect(_shop.open)
	_dig_menu.unstuck_requested.connect(unstick_player)
	_dig_menu.bind_coop(_coop)
	for menu_signal: Signal in [_shop.toggled, _console.toggled, _dig_menu.toggled]:
		menu_signal.connect(_on_menu_toggled)
	_spawner.local_player_spawned.connect(_on_local_player_spawned)
	_spawner.start()


func _exit_tree() -> void:
	GameSession.end()


## Throws away the carved ice and starts the current find again (cheat
## `new_dig`). Same as replaying the level from the Dig menu.
func start_new_dig() -> void:
	_progression.request_start_level(_progression.current_index)


func _on_level_started(_index: int, definition: SpecimenDefinition) -> void:
	_build_level(definition)


## Builds everything for one find. Runs on every PC (the level start itself
## is networked by ProgressionService), and gives the same result everywhere.
func _build_level(definition: SpecimenDefinition) -> void:
	var size: Vector3 = definition.block_size
	_block.position = Vector3(-size.x * 0.5, 0.0, -size.z * 0.5)
	if _specimen != null:
		_block.remove_child(_specimen)
		_specimen.queue_free()
	_specimen = definition.scene.instantiate() as Specimen
	_block.add_child(_specimen)
	_specimen.position = size * definition.position_in_block
	_specimen.setup(definition)
	_ice.build_block(size, definition.cell_size, _specimen)
	_specimen_service.set_specimen(_specimen)
	_specimen_service.recheck_all(_block.volume)
	_sell_crate.position = Vector3(size.x * 0.5 + STATION_GAP, _sell_crate.position.y, 1.2)
	_shop_table.position = Vector3(size.x * 0.5 + STATION_GAP, _shop_table.position.y, -1.2)
	_spawn_point.position = Vector3(0.0, 0.1, size.z * 0.5 + SPAWN_GAP)
	if is_instance_valid(_player):
		_player.global_position = _spawn_point.global_position
	Log.info(&"progression", "Built level: %s (block %s, cell %.3f m)" % [
		definition.display_name, size, _block.volume.cell_size])


## Moves the local player back to the start point (Get unstuck button and the
## `unstuck` cheat). See BUGS B-005.
func unstick_player() -> void:
	if is_instance_valid(_player):
		_player.teleport_to(_spawn_point.global_position)


func _on_local_player_spawned(player: PlayerController) -> void:
	_player = player
	_hud.bind_player(player)


func _on_menu_toggled(_is_open: bool) -> void:
	if is_instance_valid(_player):
		var any_open: bool = _shop.is_open() or _console.is_open() or _dig_menu.is_open()
		_player.set_input_enabled(not any_open)


func _register_debug() -> void:
	_overlay.register_panel("Network", Net.debug_lines)
	_overlay.register_panel("Co-op", _coop.debug_lines)
	_overlay.register_panel("Steam", Net.steam.debug_lines)
	_overlay.register_panel("Level", _progression.debug_lines)
	_overlay.register_panel("Ice", _ice.debug_lines)
	_overlay.register_panel("Specimen", _specimen_service.debug_lines)
	_overlay.register_panel("Pack", _inventory.debug_lines)
	_overlay.register_panel("Economy", _economy.debug_lines)
	_overlay.register_panel("Upgrades", _upgrades.debug_lines)
	_overlay.register_panel("Player", func() -> PackedStringArray:
		return _player.debug_lines() if is_instance_valid(_player) else PackedStringArray())
	_overlay.register_panel("Tool", func() -> PackedStringArray:
		return _player.tool_user.debug_lines() if is_instance_valid(_player) else PackedStringArray())
	IceCheats.register(_console, _ice)
	SpecimenCheats.register(_console, _specimen_service, _ice)
	EconomyCheats.register(_console, _economy)
	InventoryCheats.register(_console, _inventory)
	UpgradeCheats.register(_console, _upgrades)
	ProgressionCheats.register(_console, _progression)
	PlayerCheats.register(_console, func() -> PlayerController: return _player if is_instance_valid(_player) else null)
	SaveCheats.register(_console)
	CoopCheats.register(_console, _coop)
	_console.register(&"unstuck", "Move yourself back to the start point",
		func(_args: PackedStringArray) -> String:
			unstick_player()
			return "moved to the start")
	_console.register(&"new_dig", "Start the current find again on a fresh block",
		func(_args: PackedStringArray) -> String:
			start_new_dig()
			return "fresh block ready")
