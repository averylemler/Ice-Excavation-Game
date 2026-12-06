extends Node3D
## The Tier 1 dig site. Assembles the features and wires them together
## ("call down, signal up": this level is the parent that connects siblings).
## Startup order (see _ready): register services -> spawn specimen -> build
## ice -> load save -> debug tools -> UI -> players.
## Must NOT contain gameplay rules; those live in the services.

@export var specimen_definition: SpecimenDefinition

@onready var _ice: IceService = %IceService
@onready var _specimen_service: SpecimenService = %SpecimenService
@onready var _inventory: InventoryService = %InventoryService
@onready var _economy: EconomyService = %EconomyService
@onready var _upgrades: UpgradeService = %UpgradeService
@onready var _block: IceBlock = %IceBlock
@onready var _shop_table: Interactable = %ShopTable
@onready var _spawner: PlayerSpawner = %PlayerSpawner
@onready var _hud: Hud = %Hud
@onready var _shop: ShopPanel = %ShopPanel
@onready var _overlay: DebugOverlay = %DebugOverlay
@onready var _console: CheatConsole = %CheatConsole

var _specimen: Specimen = null
var _player: PlayerController = null


func _ready() -> void:
	GameSession.begin(_ice, _specimen_service, _inventory, _economy, _upgrades)
	_specimen = specimen_definition.scene.instantiate() as Specimen
	_block.add_child(_specimen)
	_specimen.position = specimen_definition.block_size * Vector3(0.5, 0.45, 0.5)
	_specimen.setup(specimen_definition)
	_ice.build_block(specimen_definition.block_size, _specimen)
	_specimen_service.setup(_specimen, _ice)
	if not SaveService.load_into_session():
		_specimen_service.recheck_all(_block.volume)
	_register_debug()
	_hud.bind_services()
	_shop.bind_services()
	_shop_table.interacted.connect(_shop.open)
	_shop.toggled.connect(_on_menu_toggled)
	_console.toggled.connect(_on_menu_toggled)
	_spawner.local_player_spawned.connect(_on_local_player_spawned)
	_spawner.start()


func _exit_tree() -> void:
	GameSession.end()


## Throws away the carved ice and starts the same specimen again (cheat
## `new_dig`). Money and upgrades are kept, like moving on to a new block.
func start_new_dig() -> void:
	_ice.build_block(specimen_definition.block_size, _specimen)
	_specimen_service.host_reset()
	_specimen_service.recheck_all(_block.volume)


func _on_local_player_spawned(player: PlayerController) -> void:
	_player = player
	_hud.bind_player(player)


func _on_menu_toggled(is_open: bool) -> void:
	if _player != null:
		_player.set_input_enabled(not (is_open or _shop.is_open() or _console.is_open()))


func _register_debug() -> void:
	_overlay.register_panel("Network", Net.debug_lines)
	_overlay.register_panel("Ice", _ice.debug_lines)
	_overlay.register_panel("Specimen", _specimen_service.debug_lines)
	_overlay.register_panel("Pack", _inventory.debug_lines)
	_overlay.register_panel("Economy", _economy.debug_lines)
	_overlay.register_panel("Upgrades", _upgrades.debug_lines)
	_overlay.register_panel("Player", func() -> PackedStringArray:
		return _player.debug_lines() if _player != null else PackedStringArray())
	_overlay.register_panel("Tool", func() -> PackedStringArray:
		return _player.tool_user.debug_lines() if _player != null else PackedStringArray())
	IceCheats.register(_console, _ice)
	SpecimenCheats.register(_console, _specimen_service, _ice)
	EconomyCheats.register(_console, _economy)
	InventoryCheats.register(_console, _inventory)
	UpgradeCheats.register(_console, _upgrades)
	PlayerCheats.register(_console, func() -> PlayerController: return _player)
	SaveCheats.register(_console)
	_console.register(&"new_dig", "Start a fresh block (keeps money and upgrades)",
		func(_args: PackedStringArray) -> String:
			start_new_dig()
			return "fresh block ready")
