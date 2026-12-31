class_name PitSiteUi
extends Node
## Wires the UI pass into the pit level (Avery): the B build menu and its
## entries (which service owns what), the bottom-left hints that change with
## what the player is doing, the "Dig here" sign, and the "UI" debug panel
## and cheats.
## Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules; it only reads services to decide what to show.

## The build menu opened or closed (the level pauses walking).
signal menu_toggled(is_open: bool)

const DIG_HERE_SIGN: PackedScene = preload("res://levels/props/dig_here_sign.tscn")

var build_menu: BuildMenu = BuildMenu.new()
var dig_here: Node3D = DIG_HERE_SIGN.instantiate() as Node3D

var _hud: Hud = null
var _automation: PitSiteAutomation = null
var _scanner: Scanner = null
var _player: PlayerController = null
var _terrain: PitTerrain = null


## Adds the build menu and sets the HUD's hint source.
func setup(hud: Hud, automation: PitSiteAutomation, scanner: Scanner, terrain: PitTerrain,
		overlay: DebugOverlay, console: CheatConsole) -> void:
	name = "Ui"
	_hud = hud
	_automation = automation
	_scanner = scanner
	_terrain = terrain
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "BuildMenuLayer"
	layer.layer = 6
	add_child(layer)
	layer.add_child(build_menu)
	build_menu.set_entries(_entries())
	build_menu.toggled.connect(menu_toggled.emit)
	hud.set_hint_source(hints)
	overlay.register_panel("UI", debug_lines)
	console.register(&"ui_build", "Open the B build menu", func(_a: PackedStringArray) -> String:
		build_menu.open()
		return "build menu: " + ", ".join(build_menu.describe()))
	console.register(&"ui_controls", "Show or hide the F1 controls card", func(_a: PackedStringArray) -> String:
		hud.toggle_controls()
		return "toggled")
	console.register(&"ui_hints", "Print the hints shown bottom left", func(_a: PackedStringArray) -> String:
		return hud.shown_hints().replace("\n", "  /  "))


## The local player spawned.
func set_player(player: PlayerController) -> void:
	_player = player


## Adds more cards to the end of the build menu (other systems' wiring, e.g.
## PitSiteBuilding's lamppost, hole cover, bridge and decor).
func add_build_entries(entries: Array[Dictionary]) -> void:
	var all: Array[Dictionary] = _entries()
	all.append_array(entries)
	build_menu.set_entries(all)


## True while the build menu is open.
func menu_open() -> bool:
	return build_menu.is_open()


## A "Dig here" sign at the foot of the mound nearest the camp, facing the
## camp, so a new player knows where to start (Avery). Most Small pits have
## no room for a mound: there it stands by the nearest find in the top layer.
## Called for each pit.
func place_dig_here_sign(pit: PitService) -> void:
	var index: int = PitMounds.nearest(pit.mounds, pit.config.camp_center)
	var spot: Vector2 = PitMounds.sign_spot(pit.mounds[index], pit.config.camp_center) if index >= 0 \
			else _over_shallow_find(pit)
	dig_here.visible = spot.is_finite()
	if not dig_here.visible:
		return
	if dig_here.get_parent() == null:
		_terrain.add_child(dig_here)
	dig_here.position = Vector3(spot.x, _terrain.surface_y(), spot.y)
	var away: Vector2 = spot * 2.0 - pit.config.camp_center
	dig_here.look_at(_terrain.to_global(Vector3(away.x, _terrain.surface_y(), away.y)), Vector3.UP)


# A Small pit may have no spot for the sign. Then it was never put in the level
# and has to be freed here: left behind, it crashes the game when it closes (BUGS B-063).
func _exit_tree() -> void:
	if is_instance_valid(dig_here) and dig_here.get_parent() == null:
		dig_here.free()


# Beside the top layer's find nearest the camp, on the camp's side of it
# (pit-space x, z), or INF if every one is under the deck.
func _over_shallow_find(pit: PitService) -> Vector2:
	var best: Vector2 = Vector2.INF
	var deck: Rect2 = pit.config.camp_rect().grow(1.0)
	for entry: Dictionary in pit.layout:
		var layer: int = entry["layer"]
		var c: Vector3 = (entry["box"] as AABB).get_center()
		var at: Vector2 = Vector2(c.x, c.z)
		at += (pit.config.camp_center - at).normalized()
		if layer == 0 and not deck.has_point(at) \
				and at.distance_to(pit.config.camp_center) < best.distance_to(pit.config.camp_center):
			best = at
	return best


## The hints for the bottom-left corner, most useful first (see ContextHints).
func hints() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if not is_instance_valid(_player):
		return list
	var placer: AutomationPlacer = _automation.placer()
	if placer != null and placer.mode() != &"":
		if placer.problem() != "":
			list.append({"key": "", "text": placer.problem()})
		list.append({"key": "Click", "text": placer.hint()})
		if placer.is_laying_belt():
			_add(list, InputActions.INTERACT, "Done laying this belt")
		list.append({"key": "Esc", "text": "Stop building"})
		return list
	var pack_full: bool = GameSession.inventory.is_full(Net.local_peer_id())
	if pack_full:
		_add(list, &"", "Pack full: sell to the polar bear or load the bucket lift")
	var held: ToolDefinition = _player.tool_user.tool
	if held != null and held.cuts_lines():
		_add(list, InputActions.USE_TOOL, "Hold and drag to draw a saw line")
	else:
		_add(list, InputActions.USE_TOOL, "Chip the ice")
	if _player.tool_user.owned_tools().size() > 1:
		list.append({"key": "Wheel", "text": "Change tool"})
	if GameSession.specimen.specimen != null and not pack_full:
		_add(list, InputActions.CROUCH, "Crouch to see the find up close")
	if _depth() > 3.0 and GameSession.upgrades.is_owned(GameSession.machines.config.tether_upgrade):
		_add(list, InputActions.TETHER, "Pull up to camp")
	if _scanner.current_range() > 0.0:
		_add(list, InputActions.SCAN, "Scan for buried finds")
	_add(list, InputActions.BUILD_MENU, "Build")
	_add(list, InputActions.DIG_MENU, "Pit menu")
	_add(list, InputActions.SHOW_CONTROLS, "All controls")
	return list


## Lines for the "UI" debug panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = ["build menu open: %s" % build_menu.is_open()]
	lines.append("hints: " + _hud.shown_hints().replace("\n", " / "))
	lines.append_array(build_menu.describe())
	return lines


func _add(list: Array[Dictionary], action: StringName, text: String) -> void:
	list.append({"key": UiStyle.key_name(action) if action != &"" else "", "text": text})


# How deep the local player is (m below the original surface).
func _depth() -> float:
	return maxf(0.0, _terrain.surface_y() - _terrain.to_local(_player.global_position).y)


func _owns(upgrade: StringName) -> bool:
	return GameSession.owns(upgrade)


# What the build menu offers. Ownership is read from each feature's service.
func _entries() -> Array[Dictionary]:
	var shop: String = "Buy it in the tool shop first"
	return [
		{"id": &"ladder", "title": "Ladder", "blurb": _blurb("Climb out of a hole. Point at the foot of a wall.", &"ladder"),
			"action": InputActions.PLACE_LADDER, "owned": func() -> bool: return true, "locked_text": ""},
		{"id": &"support_beam", "title": "Support beam", "blurb": _blurb("Holds up an ice roof: no cave-ins near it.", &"support_beam"),
			"action": InputActions.PLACE_BEAM, "locked_text": shop,
			"owned": func() -> bool: return GameSession.cave_ins != null and GameSession.cave_ins.beam_limit() > 0},
		{"id": &"rappel_rope", "title": "Rappel rope", "blurb": _blurb("Hangs over the edge you point at.", &"rappel_rope"),
			"action": InputActions.PLACE_ROPE, "locked_text": shop,
			"owned": func() -> bool: return GameSession.rappel != null and GameSession.rappel.has_hooks()},
		{"id": &"ice_compactor", "title": "Ice compactor", "blurb": _blurb("Squeeze the ice in your pack to carry more.", &"ice_compactor"),
			"action": InputActions.PLACE_MACHINE, "locked_text": shop,
			"owned": func() -> bool: return GameSession.machines != null and GameSession.machines.has_compactor()},
		{"id": &"ice_robot", "title": "Ice Robot", "blurb": _blurb("Digs on its own. G on a robot picks it up.", &"robot"),
			"action": InputActions.PLACE_ROBOT, "pick": _automation.start_placing.bind(&"robot"), "locked_text": shop,
			"owned": func() -> bool: return GameSession.robots != null and GameSession.robots.robot_limit() > 0},
		{"id": &"hopper", "title": "Hopper", "action": InputActions.PLACE_HOPPER, "locked_text": shop,
			"blurb": _blurb("Robots fire their ice into it.", &"hopper"),
			"owned": func() -> bool: return GameSession.hopper != null and GameSession.hopper.has_hopper()},
		{"id": &"conveyor_belt", "title": "Conveyor belt", "action": InputActions.PLACE_BELT, "locked_text": shop,
			"blurb": _blurb("Click the machine it starts at, then the ground, then the machine it ends at.", &"belt"),
			"owned": func() -> bool: return GameSession.conveyor != null and GameSession.conveyor.has_line()},
		{"id": &"block_compactor", "title": "Block Compactor", "action": InputActions.PLACE_BLOCK_COMPACTOR, "locked_text": shop,
			"blurb": _blurb("Presses belt ice into blocks that sell for more.", &"compactor"),
			"owned": func() -> bool: return GameSession.conveyor != null and GameSession.conveyor.has_line()},
		{"id": &"trading_chute", "title": "Trading Chute", "action": InputActions.PLACE_TRADING_CHUTE, "locked_text": shop,
			"blurb": _blurb("Sells whatever a belt brings it.", &"chute"),
			"owned": func() -> bool: return GameSession.conveyor != null and GameSession.conveyor.has_chute()},
		_line_machine_entry(&"splitter", &"belt_splitter", "Shares one belt's ice between two belts out."),
		_line_machine_entry(&"silo", &"storage_silo", "Holds ice when the line backs up, then feeds it out."),
		_line_machine_entry(&"polisher", &"ice_polisher", "Polishes blocks so they sell for more. Deep ice turns clear."),
		_line_machine_entry(&"sorter", &"ice_sorter", "Sends each kind of ice down its own belt. E: pick the belts."),
	]


## Adds the Find Scanner (R) to `level` and shows what it found on the HUD.
static func setup_scanner(level: Node3D, scanner: Scanner, upgrades: UpgradeService, specimens: SpecimenService,
		config: ScannerConfig, hud: Hud) -> void:
	scanner.name = "Scanner"
	scanner.config = config
	level.add_child(scanner)
	scanner.setup(upgrades, specimens)
	scanner.scanned.connect(func(count: int, range_m: float) -> void:
		hud.show_message("Scanner: %d find%s within %.0f m" % [count, "" if count == 1 else "s", range_m]
				if range_m < 60.0 else "Scanner: %d buried find%s in the pit" % [count, "" if count == 1 else "s"]))
	scanner.scan_refused.connect(hud.show_message)


# "Climb out of a hole. Needs 20 lbs of ice." (read each time the menu opens)
func _blurb(text: String, kind: StringName) -> Callable:
	return func() -> String: return "%s Needs %s." % [text, GameSession.blueprints.cost_text(kind)]


# A line machine's card: it has no key of its own, so picking the card starts placing it.
func _line_machine_entry(kind: StringName, icon: StringName, text: String) -> Dictionary:
	var line_kind: String = AutomationKinds.LINE_KINDS[kind]
	return {"id": icon, "title": LineMachineList.TITLES[line_kind], "locked_text": "Buy it in the tool shop first",
		"blurb": _blurb(text, kind), "pick": _automation.start_placing.bind(kind),
		"owned": func() -> bool: return GameSession.line_machines != null and GameSession.line_machines.has_kind(line_kind)}
