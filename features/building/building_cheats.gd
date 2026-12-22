class_name BuildingCheats
## Console commands for building around camp (to reproduce bugs quickly).
## Registered by the level (PitSiteBuilding).


## Adds this system's commands to the console.
static func register(console: CheatConsole, service: BuildingService, lights: NightLight, get_placer: Callable) -> void:
	console.register(&"build_list", "List everything built around camp",
		func(_args: PackedStringArray) -> String:
			var lines: PackedStringArray = []
			for i: int in service.pieces.size():
				var p: Dictionary = service.pieces[i]
				lines.append("#%d %s at %s%s" % [i, p["id"], (p["pos"] as Vector3).snapped(Vector3.ONE * 0.1),
						" (open)" if p["open"] else ""])
			return "nothing built" if lines.is_empty() else "\n".join(lines))
	console.register(&"build_here", "build_here <piece id>: build a piece where you look, free (host). Ids: lamppost, hole_cover, bridge, pine, snowman, ...",
		func(args: PackedStringArray) -> String:
			if args.is_empty() or not Net.is_host():
				return "host only: build_here <piece id>"
			var id: StringName = StringName(args[0])
			if service.piece(id) == null:
				return "no piece '%s'" % id
			var placer: BlueprintPlacer = get_placer.call() as BlueprintPlacer
			if placer == null:
				return "needs a player"
			var player: PlayerController = placer.get_parent() as PlayerController
			var yaw: float = player.camera.global_rotation.y + PI
			var hit: Dictionary = placer.aim()
			var at: Vector3 = player.global_position if service.piece(id).kind == BuildPiece.Kind.BRIDGE or hit.is_empty() else hit["pos"]
			return "built" if service.host_place_free(id, at, yaw) else "can't stand there")
	console.register(&"build_toggle", "build_toggle <index>: flip a hole cover open or shut",
		func(args: PackedStringArray) -> String:
			if args.is_empty():
				return "usage: build_toggle <index> (see build_list)"
			service.request_toggle(args[0].to_int())
			return "asked")
	console.register(&"build_clear", "Take down everything built around camp (host)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			service.host_clear()
			return "cleared")
	console.register(&"lit_here", "Is there light where you stand at night? (lamps, lanterns, campfires)",
		func(_args: PackedStringArray) -> String:
			var player: Node3D = get_placer.call() as Node3D
			if player == null:
				return "needs a player"
			return "lit: %s, machines would work now: %s" % [lights.is_lit(player.global_position),
					lights.works_at_night(player.global_position)])
