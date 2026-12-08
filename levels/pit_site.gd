extends Node3D
## The open pit (prototype). Assembles the features and wires them together
## ("call down, signal up"). One big pit of layered ice around a camp deck you
## can't dig; finds are buried by layer, placed from the pit's seed.
## Startup: register services -> build surroundings and camp -> load the pit
## save (or start a new pit) -> debug tools -> UI -> players.
## When PitService announces a pit, _build_pit() makes the ice and the finds.
## Must NOT contain gameplay rules; those live in the services.

## Where things stand on the camp deck, relative to its centre (x, z).
const SPAWN_ON_DECK: Vector2 = Vector2(1.0, 0.5)
const SHOP_ON_DECK: Vector2 = Vector2(3.2, -2.4)
const CAMP_PROPS_ON_DECK: Vector2 = Vector2(-2.2, 1.4)
const DIG_HERE_SIGN: PackedScene = preload("res://levels/props/dig_here_sign.tscn")
const SCANNER_CONFIG: ScannerConfig = preload("res://data/scanner/scanner_config.tres")
const MUSEUM_CONFIG: MuseumConfig = preload("res://data/museum/museum_config.tres")

@onready var _ice: IceService = %IceService
@onready var _specimen_service: SpecimenService = %SpecimenService
@onready var _inventory: InventoryService = %InventoryService
@onready var _economy: EconomyService = %EconomyService
@onready var _upgrades: UpgradeService = %UpgradeService
@onready var _pit: PitService = %PitService
@onready var _machines: MachineService = %MachineService
@onready var _rappel: RappelService = %RappelService
@onready var _rappel_view: RappelView = %RappelView
@onready var _rumors: RumorService = %RumorService
@onready var _collection: CollectionService = %CollectionService
@onready var _village: VillageService = %VillageService
@onready var _cold_cases: ColdCaseService = %ColdCaseService
@onready var _coop: CoopService = %CoopService
@onready var _terrain: PitTerrain = %PitTerrain
@onready var _surroundings: PitSurroundings = %PitSurroundings
@onready var _machine_view: MachineView = %MachineView
@onready var _camp_props: Node3D = $Props/Camp
@onready var _bear_stand: Node3D = %BearStand
@onready var _shop_table: Interactable = %ShopTable
@onready var _spawn_point: Node3D = %SpawnPoint
@onready var _spawner: PlayerSpawner = %PlayerSpawner
@onready var _hud: Hud = %Hud
@onready var _pit_hud: PitHud = %PitHud
@onready var _shop: ShopPanel = %ShopPanel
@onready var _menu: PitMenu = %PitMenu
@onready var _overlay: DebugOverlay = %DebugOverlay
@onready var _console: CheatConsole = %CheatConsole
@onready var _loading: LoadingScreen = %LoadingScreen

var _finds: Array[Specimen] = []
var _player: PlayerController = null
var _rappel_placer: RappelPlacer = null
var _scanner: Scanner = Scanner.new()
var _snowbird: Snowbird = Snowbird.new()
var _dig_here: Node3D = DIG_HERE_SIGN.instantiate() as Node3D
var _board: FindBoard = FindBoard.new()
var _village_site: VillageSite = VillageSite.new()
var _museum: Museum = Museum.new()


func _ready() -> void:
	GameSession.begin(_ice, _specimen_service, _inventory, _economy, _upgrades, _pit, _machines, _rumors,
			_collection, _rappel)
	GameSession.village = _village
	_specimen_service.setup(_ice)
	_rumors.setup(_pit.config, _ice, _specimen_service, _pit)
	# The find flies to the board first, then the collection records it (so
	# the board waits for the landing before showing it).
	_specimen_service.specimen_freed.connect(func(_d: SpecimenDefinition, _c: float, _b: int) -> void:
		_board.fly_in(_specimen_service.finds[_specimen_service.focus_index]))
	_specimen_service.states_loaded.connect(_take_freed_finds_out)
	_collection.setup(_specimen_service)
	_cold_cases.setup(_collection)
	_pit.pit_started.connect(_build_pit)
	_pit.pit_loading.connect(func() -> void: _loading.begin("Building a new pit"))
	_terrain.ice_changed.connect(_on_ice_changed)
	_place_camp()
	_board.name = "FindBoard"
	add_child(_board)
	_board.bind(_collection)
	_museum.config = MUSEUM_CONFIG
	_museum.bind(_board, _specimen_service)  # the owl's museum, built around the board
	_village_site.name = "Village"
	add_child(_village_site)
	_village_site.setup(_village, _economy, _upgrades, _pit, _bear_stand)  # the polar bear's stand and village
	_setup_scanner()
	_machine_view.bind(_machines, _lift_world())
	_rappel_view.bind(_rappel)
	var new_size: int = PitLaunch.take_new_pit_size()  # the title screen's choice
	if new_size < 0 and Net.is_host() and SaveService.has_save():
		_loading.begin("Loading your pit")
		for i: int in PitService.LOADING_FRAMES:
			await get_tree().process_frame  # let the loading screen draw first
	if new_size >= 0 or not (Net.is_host() and SaveService.load_into_session()):
		_pit.request_new_pit(new_size)
	_register_debug()
	_hud.bind_services()
	_shop.bind_services()
	_menu.bind_services(_coop, _cold_cases)
	_cold_cases.case_closed.connect(func(case: ColdCaseDefinition, loaded: bool) -> void:
		if not loaded:
			_hud.show_message("Cold case closed: %s! Reward %s" % [case.title, Format.money(case.reward)]))
	_shop_table.interacted.connect(_shop.open)
	_menu.unstuck_requested.connect(unstick_player)
	_menu.quit_to_title_requested.connect(_quit_to_title)
	add_child(_snowbird)
	_rumors.letter_delivered.connect(func(letter: RumorLetter) -> void:
		_snowbird.deliver(_bear_stand.global_position + Vector3.UP * 1.05)
		_hud.show_message("A snowbird dropped off a letter: \"%s\" (Tab > Letters)" % letter.title))
	for menu_signal: Signal in [_shop.toggled, _console.toggled, _menu.toggled, _loading.toggled]:
		menu_signal.connect(_on_menu_toggled)
	_spawner.local_player_spawned.connect(_on_local_player_spawned)
	_spawner.start()
	GameSettings.current().changed.connect(_apply_settings)
	_apply_settings()


# Saves (host), leaves any co-op game and goes back to the title screen.
func _quit_to_title() -> void:
	SaveService.save_now()
	if Net.is_online():
		Net.leave("quit to the title screen")
	get_tree().change_scene_to_file(PitLaunch.TITLE_SCENE)


## Graphics level from the player's settings: sun, environment, ice detail.
func _apply_settings() -> void:
	var settings: GameSettings = GameSettings.current()
	settings.apply_graphics(get_viewport(), ($Environment as WorldEnvironment).environment, $Sun as DirectionalLight3D)
	_terrain.set_detail(settings.preset().ice_detail)


func _exit_tree() -> void:
	GameSession.end()


## Moves the local player back onto the camp deck (Get unstuck, `unstuck`).
func unstick_player() -> void:
	if is_instance_valid(_player):
		_player.teleport_to(_spawn_point.global_position)


## Builds the ice and buries the finds for a pit. Runs on every PC (the pit
## start itself is networked by PitService) and gives the same result everywhere.
func _build_pit(_seed: int, fresh: bool) -> void:
	var t0: int = Time.get_ticks_msec()
	_loading.begin("Building a new pit" if fresh else "Loading your pit")
	_place_camp()  # the pit's size may have changed: the camp stays at the world origin
	for find: Specimen in _finds:
		_terrain.remove_child(find)
		find.queue_free()
	_finds.clear()
	_loading.step("Freezing the ice", 0.05)
	_terrain.build()
	_loading.step("Raising the mounds", 0.15)
	_terrain.add_mounds(_pit.mounds)
	_machines.reset_for_new_pit()
	_rappel.reset_for_new_pit()
	var soft: Array[AABB] = []
	for entry: Dictionary in _pit.layout:
		_loading.step("Burying finds (%d of %d)" % [_finds.size() + 1, _pit.layout.size()],
				lerpf(0.25, 0.7, float(_finds.size()) / float(maxi(_pit.layout.size(), 1))))
		var def: SpecimenDefinition = entry["definition"]
		var box: AABB = entry["box"]
		var find: Specimen = def.scene.instantiate() as Specimen
		_terrain.add_child(find)
		find.position = box.position + box.size * def.position_in_block
		find.setup(def)
		_ice.hollow_out(find)
		soft.append(find.bounds().grow(_pit.config.find_soft_margin))
		_finds.append(find)
	_terrain.set_soft_boxes(soft)
	_ice.reset_counters()
	_specimen_service.set_specimens(_finds)
	_specimen_service.recheck_all(_terrain)
	_update_bucket_floor()
	_place_dig_here_sign()
	_loading.finish_after_meshing(_terrain.pending_rebuilds, 0.7)
	Log.info(&"pit", "Built pit %d with %d finds in %d ms" % [_pit.seed, _finds.size(), Time.get_ticks_msec() - t0])


# Puts the terrain so the camp centre is the world origin and the ice surface
# is at y = 0, then the camp, shop and spawn point on the deck (the bear's
# stand is placed by VillageSite).
func _place_camp() -> void:
	var config: PitConfig = _pit.config
	var offset: Vector3 = Vector3(-config.camp_center.x, -config.depth(), -config.camp_center.y)
	_terrain.position = offset
	_surroundings.position = offset
	_surroundings.build()
	_machines.surface_world_y = 0.0
	var deck_y: float = config.deck_height
	_spawn_point.position = Vector3(SPAWN_ON_DECK.x, deck_y + 0.1, SPAWN_ON_DECK.y)
	_shop_table.position = Vector3(SHOP_ON_DECK.x, deck_y + 0.45, SHOP_ON_DECK.y)
	_camp_props.position = Vector3(CAMP_PROPS_ON_DECK.x, deck_y, CAMP_PROPS_ON_DECK.y)
	var board_at: Vector2 = _collection.config.board_on_deck
	_board.position = Vector3(board_at.x, deck_y, board_at.y)
	_board.rotation.y = deg_to_rad(_collection.config.board_facing_degrees)


# A "Dig here" sign at the foot of the mound nearest the camp, facing the
# camp, so a new player knows where to start (Avery).
func _place_dig_here_sign() -> void:
	var index: int = PitMounds.nearest(_pit.mounds, _pit.config.camp_center)
	_dig_here.visible = index >= 0
	if index < 0:
		return
	if _dig_here.get_parent() == null:
		_terrain.add_child(_dig_here)
	var spot: Vector2 = PitMounds.sign_spot(_pit.mounds[index], _pit.config.camp_center)
	_dig_here.position = Vector3(spot.x, _terrain.surface_y(), spot.y)
	var away: Vector2 = spot * 2.0 - _pit.config.camp_center
	_dig_here.look_at(_terrain.to_global(Vector3(away.x, _terrain.surface_y(), away.y)), Vector3.UP)


# Freed finds are on the board, not in the ice (after a save or a join).
func _take_freed_finds_out() -> void:
	for i: int in _finds.size():
		if _specimen_service.is_freed(i):
			_finds[i].take_out_of_ice()


func _lift_world() -> Vector3:
	var lift: Vector2 = _pit.config.camp_center + _machines.config.lift_from_camp
	return _terrain.to_global(Vector3(lift.x, _terrain.surface_y(), lift.y))


func _on_ice_changed(area: AABB) -> void:
	var lift: Vector2 = _pit.config.camp_center + _machines.config.lift_from_camp
	if lift.x >= area.position.x - 0.5 and lift.x <= area.end.x + 0.5 \
			and lift.y >= area.position.z - 0.5 and lift.y <= area.end.z + 0.5:
		_update_bucket_floor()


# Same on every PC: reads the ice below the lift's rope.
func _update_bucket_floor() -> void:
	var lift: Vector2 = _pit.config.camp_center + _machines.config.lift_from_camp
	var floor_y: float = _terrain.floor_height(lift.x, lift.y, _terrain.surface_y())
	var world_y: float = _terrain.to_global(Vector3(lift.x, maxf(floor_y, 0.0), lift.y)).y
	_machines.bucket_depth = -world_y
	_machine_view.set_bucket_floor(world_y)


func _on_local_player_spawned(player: PlayerController) -> void:
	_player = player
	_hud.bind_player(player)
	_pit_hud.bind(player, _terrain)
	_on_menu_toggled(_loading.is_open())  # no walking off while the pit loads
	var placer: MachinePlacer = MachinePlacer.new()
	placer.name = "MachinePlacer"
	player.add_child(placer)
	placer.bind(_machines, player)
	_scanner.player = player
	var tether: Tether = Tether.new()
	tether.name = "Tether"
	player.add_child(tether)
	tether.bind(_machines, player, _spawn_point, _machines.surface_world_y)
	tether.message.connect(_hud.show_message)
	_rappel_placer = RappelPlacer.new()
	_rappel_placer.name = "RappelPlacer"
	player.add_child(_rappel_placer)
	_rappel_placer.bind(_rappel, player)


func _on_menu_toggled(_is_open: bool) -> void:
	if is_instance_valid(_player):
		var any_open: bool = _shop.is_open() or _console.is_open() or _menu.is_open() or _loading.is_open()
		_player.set_input_enabled(not any_open)


func _register_debug() -> void:
	_overlay.register_panel("Pit", _pit.debug_lines)
	_overlay.register_panel("Machines", _machines.debug_lines)
	_overlay.register_panel("Rumors", _rumors.debug_lines)
	_overlay.register_panel("Scanner", _scanner.debug_lines)
	_overlay.register_panel("Collection", _collection.debug_lines)
	_overlay.register_panel("Settings", GameSettings.current().debug_lines)
	SettingsCheats.register(_console)
	CollectionCheats.register(_console, _collection)
	_overlay.register_panel("Cases", _cold_cases.debug_lines)
	ColdCaseCheats.register(_console, _cold_cases, _collection)
	var get_player: Callable = func() -> PlayerController: return _player if is_instance_valid(_player) else null
	_village_site.register_debug(_overlay, _console, get_player)
	MuseumCheats.register(_overlay, _console, _museum, get_player)
	LevelCommon.register_shared(_overlay, _console, _coop, get_player)
	PitCheats.register(_console, _pit, _terrain, _ice, _specimen_service, get_player)
	MachineCheats.register(_console, _machines, _upgrades)
	_overlay.register_panel("Rappel", _rappel.debug_lines)
	RappelCheats.register(_console, _rappel, _upgrades, func() -> RappelPlacer:
		return _rappel_placer if is_instance_valid(_rappel_placer) else null)
	RumorCheats.register(_console, _rumors)
	_console.register(&"scan", "Light up every buried find in the pit (no scanner needed)",
		func(_args: PackedStringArray) -> String:
			_scanner.scan(true)
			return "scanned: %d finds" % _scanner.last_count)
	_console.register(&"unstuck", "Move yourself back onto the camp deck",
		func(_args: PackedStringArray) -> String:
			unstick_player()
			return "back at camp")


func _setup_scanner() -> void:
	_scanner.name = "Scanner"
	_scanner.config = SCANNER_CONFIG
	add_child(_scanner)
	_scanner.setup(_upgrades, _specimen_service)
	_scanner.scanned.connect(func(count: int, range_m: float) -> void:
		_hud.show_message("Scanner: %d find%s within %.0f m" % [count, "" if count == 1 else "s", range_m]
				if range_m < 60.0 else "Scanner: %d buried find%s in the pit" % [count, "" if count == 1 else "s"]))
	_scanner.scan_refused.connect(_hud.show_message)
