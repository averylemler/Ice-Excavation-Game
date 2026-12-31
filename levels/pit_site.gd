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
var _scanner: Scanner = Scanner.new()
var _snowbird: Snowbird = Snowbird.new()
var _village_site: VillageSite = VillageSite.new()
var _museum: Museum = Museum.new()
var _expedition_site: PitSiteExpedition = PitSiteExpedition.new()
var _chamber_site: PitSiteChamber = PitSiteChamber.new()
var _stuck_guard: PitStuckGuard = PitStuckGuard.new()
var _hazards: PitSiteHazards = PitSiteHazards.new()  # caves, cave-ins, cold
var _automation: PitSiteAutomation = PitSiteAutomation.new()  # ice robots, hopper, conveyor line
var _ui: PitSiteUi = PitSiteUi.new()  # build menu, hints
var _sawing: PitSiteSawing = PitSiteSawing.new()  # saw lines, ice blocks
var _survival: PitSiteSurvival = PitSiteSurvival.new()  # death, game over, sleeping in the tent
var _tool_rack: PitSiteToolRack = PitSiteToolRack.new()  # store, sell back or delete tools
var _building: PitSiteBuilding = PitSiteBuilding.new()  # lampposts, hole covers, bridges, decor
var _bucket: PitSiteBucket = PitSiteBucket.new()  # bucket lift rope and floor
var _audio: PitSiteAudio = PitSiteAudio.new()  # every sound
var _guide: PitSiteGuide = PitSiteGuide.new()  # next goal, the bear that leads, first-time hints
var _menu_checks: Array[Callable] = []  # one "is it open" check per menu (_watch_menus)


func _ready() -> void:
	GameSession.begin(_ice, _specimen_service, _inventory, _economy, _upgrades, _pit, _machines, _rumors,
			_collection, _rappel)
	GameSession.village = _village
	add_child(_expedition_site)
	_expedition_site.setup($Services, ($Environment as WorldEnvironment).environment, $Sun as DirectionalLight3D)
	_specimen_service.setup(_ice)
	_rumors.setup(_pit.config, _ice, _specimen_service, _pit)
	# The find flies to its museum stand first, then the collection records it
	# (so the stand waits for the landing before showing it).
	_specimen_service.specimen_freed.connect(func(_d: SpecimenDefinition, _c: float, _b: int) -> void:
		_museum.fly_in(_specimen_service.finds[_specimen_service.focus_index]))
	_specimen_service.states_loaded.connect(_take_freed_finds_out)
	_collection.setup(_specimen_service)
	_cold_cases.setup(_collection)
	_pit.pit_started.connect(_build_pit)
	add_child(_hazards)
	_hazards.setup(self, _terrain, _spawn_point, _hud.show_message)  # after _build_pit: caves are carved into its ice
	_hud.add_corner_card(_hazards.warmth_card())
	add_child(_survival)
	_survival.setup($Services, _camp_props, _spawn_point, _hazards, _hud.show_message)
	add_child(_automation)
	_automation.setup(self, _terrain, _overlay, _console, _hud.show_message)  # after _build_pit: finds get ice shells
	add_child(_sawing)
	_sawing.setup($Services, _terrain, _pit, _hud.show_message)
	add_child(_tool_rack)
	_tool_rack.setup($Services, _shop_table, _overlay, _console)
	_pit.pit_loading.connect(func() -> void: _loading.begin("Building a new pit"))
	add_child(_chamber_site)
	add_child(_stuck_guard)
	_chamber_site.setup(self, _pit, _terrain, _surroundings.rock_material, _hud.show_message, unstick_player)
	_museum.config = MUSEUM_CONFIG
	add_child(_museum)
	_museum.bind(_collection, _specimen_service, _pit.config)  # the owl's walk-in museum past the rim
	_museum.follow_light($Sun as DirectionalLight3D, GameSession.day_night)
	_place_camp()
	_village_site.name = "Village"
	add_child(_village_site)
	_village_site.setup(_village, _economy, _upgrades, _pit, _bear_stand)  # the polar bear's stand and village
	_village_site.stand_moved.connect(_automation.conveyor.retrace)  # belts can end at the stand
	_automation.conveyor.retrace()
	PitSiteUi.setup_scanner(self, _scanner, _upgrades, _specimen_service, SCANNER_CONFIG, _hud)
	PitSiteLooks.attach(self, _upgrades, _museum, _village_site, _bear_stand, _camp_props, _terrain, _overlay)
	add_child(_ui)
	_ui.setup(_hud, _automation, _scanner, _terrain, _overlay, _console)
	add_child(_building)
	_building.setup($Services, _terrain, _pit, _ui, _automation, _hud.show_message)
	_building.bind_clock(GameSession.day_night)
	add_child(_bucket)
	_bucket.setup(_machines, _machine_view, _terrain, _pit)  # the bucket lift's rope and floor
	_rappel_view.bind(_rappel)
	add_child(_audio)
	_audio.setup($Players, _camp_props, _village_site.view.looks_anchor, _scanner, _cold_cases, _hazards, _survival)
	add_child(_guide)
	_guide.setup({&"mound": _ui.dig_here, &"stand": _bear_stand, &"shop": _shop_table, &"tent": _survival.bag, &"board": _automation.worker_view.board()},
			_hazards.cold, _village_site.view, _terrain, _hud, _pit_hud, _any_menu_open)
	var new_size: int = PitLaunch.take_new_pit_size()  # the title screen's choice
	if new_size < 0 and Net.is_host() and SaveService.has_save():
		_loading.begin("Loading your pit")
		for i: int in PitService.LOADING_FRAMES:
			await get_tree().process_frame  # let the loading screen draw first
	if new_size >= 0 or not (Net.is_host() and SaveService.load_into_session()):
		_pit.request_new_pit(new_size)
	_register_debug()
	_hud.bind_services()
	if SaveService.loaded_backup_at != "":  # said once the loading screen has closed
		_loading.toggled.connect(func(_open: bool) -> void:
			_hud.show_message("Your save was damaged, so this is the backup from %s." % BackupList.when(SaveService.loaded_backup_at)),
			CONNECT_ONE_SHOT)
	_shop.bind_services()
	_menu.bind_services(_coop, _cold_cases, _expedition_site.service)
	_expedition_site.bind_hud(_hud.show_message)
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
	_watch_menus()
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
	_bucket.update_floor()
	_ui.place_dig_here_sign(_pit)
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
	_museum.place()  # past the rim, which moves with the pit's size


# Freed finds are in the museum, not in the ice (after a save or a join).
func _take_freed_finds_out() -> void:
	for i: int in _finds.size():
		if _specimen_service.is_freed(i):
			_finds[i].take_out_of_ice()


func _on_local_player_spawned(player: PlayerController) -> void:
	_player = player
	_hud.bind_player(player)
	_pit_hud.bind(player, _terrain)
	_on_menu_toggled(_loading.is_open())  # no walking off while the pit loads
	_scanner.player = player
	_chamber_site.set_player(player)
	_stuck_guard.bind(player, _terrain)
	_hazards.set_player(player)
	_survival.set_player(player)
	_automation.set_player(player)
	_ui.set_player(player)
	_sawing.set_player(player)
	_guide.set_player(player)
	PitPlayerGear.attach(player, _machines, _spawn_point, _hud.show_message)
	_audio.set_player(player)


# Every screen that stops the player walking while it is open: its "toggled"
# signal and its "is it open" check. A new menu is one more line here.
func _watch_menus() -> void:
	for menu: Array in [[_shop.toggled, _shop.is_open], [_console.toggled, _console.is_open],
			[_menu.toggled, _menu.is_open], [_loading.toggled, _loading.is_open],
			[_automation.menu_toggled, _automation.menu_open], [_ui.menu_toggled, _ui.menu_open],
			[_survival.menu_toggled, _survival.menu_open], [_tool_rack.menu_toggled, _tool_rack.menu_open],
			[_building.menu_toggled, _building.menu_open]]:
		(menu[0] as Signal).connect(_on_menu_toggled)
		if menu[0] != _loading.toggled:
			(menu[0] as Signal).connect(_audio.menus.on_menu_toggled)
		_menu_checks.append(menu[1] as Callable)


func _on_menu_toggled(_is_open: bool) -> void:
	if is_instance_valid(_player):
		_player.set_input_enabled(not _any_menu_open())


func _any_menu_open() -> bool:
	return _menu_checks.any(func(is_open: Callable) -> bool: return is_open.call())


func _register_debug() -> void:
	PitSiteDebug.register(_overlay, _console, _coop, _terrain, _cold_cases, _village_site, _museum,
			_expedition_site.service, _scanner, _chamber_site.chamber,
			func() -> PlayerController: return _player if is_instance_valid(_player) else null, _automation.placer)
	_overlay.register_panel("Stuck guard", _stuck_guard.debug_lines)
	_hazards.register_debug(_overlay, _console)
	_sawing.register_debug(_overlay, _console)
	_survival.register_debug(_overlay, _console)
	_building.register_debug(_overlay, _console)
	_audio.register_debug(_overlay, _console)
	_guide.register_debug(_overlay, _console)
	_console.register(&"scan", "Light up every buried find in the pit (no scanner needed)",
		func(_args: PackedStringArray) -> String:
			_scanner.scan(true)
			return "scanned: %d finds" % _scanner.last_count)
	_console.register(&"unstuck", "Move yourself back onto the camp deck",
		func(_args: PackedStringArray) -> String:
			unstick_player()
			return "back at camp")

