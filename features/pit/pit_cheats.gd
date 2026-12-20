class_name PitCheats
## Console commands for the open pit. Registered by the pit level.

## Radius (m) of each chip `pit_shaft` uses, and how far apart chips go.
const SHAFT_CHIP: float = 0.45


## Adds this system's commands to the console. get_player: Callable() -> PlayerController.
static func register(console: CheatConsole, pit: PitService, terrain: PitTerrain, ice: IceService,
		specimens: SpecimenService, chamber: PitChamber, get_player: Callable) -> void:
	_register_chamber(console, pit, terrain, chamber, get_player)
	console.register(&"pit_new", "Start a brand new pit (random finds)",
		func(_args: PackedStringArray) -> String:
			pit.request_new_pit()
			return "new pit requested")
	console.register(&"pit_seed", "pit_seed <number>: start the pit with this seed (same finds every time)",
		func(args: PackedStringArray) -> String:
			if not Net.is_host() or args.is_empty():
				return "host only; usage pit_seed 1234"
			pit.host_start_pit(args[0].to_int())
			return "pit %d" % pit.seed)
	console.register(&"pit_finds", "List the finds of this pit and where they are",
		func(_args: PackedStringArray) -> String:
			return "\n".join(pit.debug_lines()))
	console.register(&"pit_goto_find", "pit_goto_find <n>: teleport next to find n (1 = first) and focus it",
		func(args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call()
			var n: int = (args[0].to_int() if args.size() > 0 else 1) - 1
			if player == null or n < 0 or n >= specimens.finds.size():
				return "no such find (there are %d)" % specimens.finds.size()
			var box: AABB = specimens.finds[n].bounds()
			player.noclip = true
			player.teleport_to(terrain.to_global(box.get_center() + Vector3(0.0, 0.0, box.size.z * 0.5 + 0.6)))
			specimens.focus_on(n)
			return "noclip on (type noclip to turn it off); at %s" % specimens.finds[n].definition.display_name)
	console.register(&"pit_shaft", "pit_shaft <depth m>: dig a shaft straight down where you stand (any ice)",
		func(args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call()
			if not Net.is_host() or player == null:
				return "host only"
			var depth: float = args[0].to_float() if args.size() > 0 else 4.0
			var at: Vector3 = terrain.to_local(player.global_position)
			var y: float = terrain.surface_y()
			var seed: int = 700000
			while y > terrain.surface_y() - depth:
				for dx: float in [-SHAFT_CHIP, 0.0, SHAFT_CHIP]:
					for dz: float in [-SHAFT_CHIP, 0.0, SHAFT_CHIP]:
						ice.host_carve_exact(CarveOp.create(Vector3(at.x + dx, y, at.z + dz), SHAFT_CHIP, 0.1, seed, 0.0, 0.0))
						seed += 1
				y -= SHAFT_CHIP
			return "shaft dug %.1f m" % depth)
	console.register(&"pit_sealed", "pit_sealed on|off: hide ice around sealed pockets the camera can't see (BUGS B-028; off = draw all, to compare)",
		func(args: PackedStringArray) -> String:
			terrain.air_map.enabled = args.is_empty() or args[0] != "off"
			terrain.air_map.drawn_changed.emit()
			return terrain.air_map.debug_lines()[0])
	console.register(&"ice_smooth", "ice_smooth <blend> <fin passes>: how smooth newly dug ice is (0 0 = old sharp ice; host)",
		func(args: PackedStringArray) -> String:
			if not Net.is_host() or args.size() < 2:
				return "host only; usage ice_smooth 1.0 2 (now: %s)" % terrain.debug_lines()[3]
			terrain.set_smoothing(args[0].to_float(), args[1].to_int())
			return terrain.debug_lines()[3])
	console.register(&"pit_carve_test", "Fire a fixed carve at the surface next to camp (reproducible)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			var c: Vector2 = pit.config.camp_center + Vector2(pit.config.camp_size.x * 0.5 + 1.5, 0.0)
			var op: CarveOp = CarveOp.create(Vector3(c.x, terrain.surface_y(), c.y), 0.25, 0.35, 12345)
			ice.host_carve_exact(op)
			return "carved; %s" % " | ".join(terrain.debug_lines()))


# Cheats for the chamber under the pit and its final find.
static func _register_chamber(console: CheatConsole, pit: PitService, terrain: PitTerrain, chamber: PitChamber,
		get_player: Callable) -> void:
	console.register(&"pit_chamber", "Teleport down into the chamber beside the final find",
		func(_args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call()
			if player == null:
				return "no player"
			player.teleport_to(terrain.to_global(chamber.floor_spot()))
			return "in the chamber with %s" % (pit.final_find.display_name if pit.final_find != null else "nothing")
	)
	console.register(&"pit_bottom", "Teleport (noclip) into the last ice just above the chamber, to dig through",
		func(_args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call()
			if player == null:
				return "no player"
			var spot: Vector2 = pit.config.camp_center + Vector2(pit.config.camp_size.x * 0.5 + 3.0, 0.0)
			player.noclip = true
			player.teleport_to(terrain.to_global(Vector3(spot.x, pit.config.floor_y() + 0.5, spot.y)))
			return "noclip on (type noclip to turn it off); dig down to break through")
	console.register(&"pit_claim", "Claim this pit's final find without going down",
		func(_args: PackedStringArray) -> String:
			pit.request_claim_final()
			return "claim requested")
