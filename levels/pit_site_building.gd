class_name PitSiteBuilding
extends Node
## Wires building around camp into the pit level (Avery's Building and Decor
## category): makes the BuildingService (under Services, so its RPC path
## matches on every PC), its view, the night-light rule machines follow
## (GameSession.lights, AutomationWork), the build menu cards (Lamppost,
## Hole cover, Bridge, Decor) and the Decor sub-menu, the local player's
## BuildingPlacer, the bridges' walk surfaces for the bears, the nightfall
## hint, and the "Building" debug panel and cheats. Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules (they live in BuildingService and NightLight).

## The Decor menu opened or closed (the level pauses walking).
signal menu_toggled(is_open: bool)

const DAY_NIGHT_CONFIG: DayNightConfig = preload("res://data/daynight/day_night_config.tres")

var service: BuildingService = BuildingService.new()
var view: BuildingView = BuildingView.new()
var lights: NightLight = null
var decor_menu: BuildMenu = BuildMenu.new()

var _placer: BuildingPlacer = BuildingPlacer.new()
var _show_message: Callable = Callable()


## Makes the service under `services` and wires everything. Call after the
## level's PitSiteUi is set up (it adds cards to its build menu).
func setup(services: Node, terrain: PitTerrain, pit: PitService, ui: PitSiteUi, show_message: Callable) -> void:
	name = "Building"
	_show_message = show_message
	service.name = "BuildingService"
	services.add_child(service)
	service.setup(terrain, pit.config)
	GameSession.building = service
	lights = NightLight.new(service, DAY_NIGHT_CONFIG.lantern_spots)
	GameSession.lights = lights
	AutomationWork.set_rule(lights.works_at_night)
	view.name = "BuildingView"
	add_child(view)
	view.bind(service)
	service.pieces_changed.connect(func(_loaded: bool) -> void: _share_bridges())
	pit.pit_started.connect(func(_seed: int, fresh: bool) -> void:
		if fresh:
			service.reset_for_new_pit())
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "DecorMenuLayer"
	layer.layer = 6
	add_child(layer)
	decor_menu.title = "Decor"
	decor_menu.opens_with_key = false
	layer.add_child(decor_menu)
	decor_menu.toggled.connect(menu_toggled.emit)
	decor_menu.set_entries(_cards(BuildPiece.Kind.DECOR))
	var main: Array[Dictionary] = []
	for kind: BuildPiece.Kind in [BuildPiece.Kind.LAMP, BuildPiece.Kind.COVER, BuildPiece.Kind.BRIDGE]:
		main.append_array(_cards(kind))
	main.append({"id": &"decor", "title": "Decor", "blurb": "Trees, snowmen, benches and more for camp and Bearville.",
		"locked_text": "Buy decor in the shop's Building and Decor tab", "pick": decor_menu.open,
		"owned": func() -> bool: return _cards(BuildPiece.Kind.DECOR).any(func(c: Dictionary) -> bool: return (c["owned"] as Callable).call())})
	ui.add_build_entries(main)
	_placer.message.connect(show_message)
	GameSession.session_ending.connect(func() -> void: AutomationWork.set_rule(Callable()))


## The local player spawned: give them the builder.
func set_player(player: PlayerController) -> void:
	if _placer.get_parent() != null:
		_placer.get_parent().remove_child(_placer)
	_placer.name = "BuildingPlacer"
	player.add_child(_placer)
	_placer.bind(service, player)


## Wires the clock's nightfall hint. Call once the day/night service exists.
func bind_clock(clock: DayNightService) -> void:
	clock.night_started.connect(func(_day: int, fresh: bool) -> void:
		if fresh:
			_warn_dark_machines())


## True while the Decor menu is open.
func menu_open() -> bool:
	return decor_menu.is_open()


## Adds the "Building" debug panel and the cheats.
func register_debug(overlay: DebugOverlay, console: CheatConsole) -> void:
	overlay.register_panel("Building", func() -> PackedStringArray:
		var lines: PackedStringArray = service.debug_lines()
		lines.append_array(view.debug_lines())
		return lines)
	BuildingCheats.register(console, service, lights, _placer)


# One card per piece of `kind`.
func _cards(kind: BuildPiece.Kind) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for def: BuildPiece in service.config.pieces:
		if def.kind != kind:
			continue
		var id: StringName = def.id
		list.append({"id": id, "title": def.title, "blurb": def.blurb, "locked_text": "Buy it in the shop's Building and Decor tab",
			"pick": _placer.place.bind(id), "owned": func() -> bool: return service.unlocked(id)})
	return list


# Tells the bears' walk grid where bridges are (the bears thread adds
# WorkerPaths.set_walk_surfaces; until it lands, bears simply ignore bridges).
func _share_bridges() -> void:
	if GameSession.workers == null or not GameSession.workers.paths.has_method(&"set_walk_surfaces"):
		return
	var boxes: Array[AABB] = []
	for p: Dictionary in service.pieces:
		var def: BuildPiece = service.piece(BuildingService.id_of(p))
		if def != null and def.kind == BuildPiece.Kind.BRIDGE:
			var start: Vector3 = p["pos"]
			var yaw: float = p["yaw"]
			var length: float = p["length"]
			boxes.append_array(BuildingRules.bridge_boxes(start, yaw, length, service.config.bridge_width))
	GameSession.workers.paths.call(&"set_walk_surfaces", boxes)


# At nightfall: say which robots stop until morning.
func _warn_dark_machines() -> void:
	var robots: RobotService = GameSession.robots
	if robots == null:
		return
	var dark: int = 0
	for i: int in robots.robots.size():
		dark += 0 if robots.works_now(i) else 1
	if dark > 0:
		_show_message.call("Night: %d Ice Robot%s stopped until morning. A lamppost nearby keeps machines working (B > Lamppost)."
				% [dark, "" if dark == 1 else "s"])
