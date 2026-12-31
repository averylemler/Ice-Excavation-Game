class_name PitSiteLooks
## Wires visible upgrades into the pit level (Avery: upgrades should change
## how things look): makes the UpgradeLooks node, registers its anchors (the
## museum, its giant finds hall, Bearville's square, the bear's stand, the
## camp) and adds the Robot Floodlights view, museum ticket income and the "Upgrade looks" debug
## panel. Bearville's lampposts and posters are VillageDecor's; the museum's glass cases are the museum's own (Museum._apply_glass).
## Must NOT contain gameplay rules.


## Adds everything to `level`. Call after the museum, village and robots are set up.
static func attach(level: Node3D, upgrades: UpgradeService, museum: Museum, village: VillageSite, stand: Node3D,
		camp: Node3D, terrain: PitTerrain, overlay: DebugOverlay) -> UpgradeLooks:
	var looks: UpgradeLooks = UpgradeLooks.new()
	level.add_child(looks)
	looks.bind(upgrades)
	looks.add_anchor(&"museum", museum.front_anchor)
	looks.add_anchor(&"museum_hall", museum.hall_anchor)
	looks.add_anchor(&"museum_giant", museum.giant_anchor)
	looks.add_anchor(&"museum_centre", museum.centre_anchor)
	looks.add_anchor(&"bearville", village.view.looks_anchor)
	village.view.decor.bind(upgrades, looks.footprints(&"bearville"))
	looks.add_anchor(&"bear_stand", stand)
	looks.add_anchor(&"camp", camp)
	if GameSession.robots != null:
		var lamps: RobotLamps = RobotLamps.new()
		level.add_child(lamps)
		lamps.bind(GameSession.robots, terrain, upgrades)
	if GameSession.day_night != null:
		var tickets: MuseumTickets = MuseumTickets.new()
		level.add_child(tickets)
		tickets.bind(GameSession.day_night, GameSession.collection)
	overlay.register_panel("Upgrade looks", looks.debug_lines)
	return looks
