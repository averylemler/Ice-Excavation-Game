class_name CaveCheats
## Console commands for the hidden caves. Registered by the level (PitSiteHazards).


## Adds this system's commands to the console.
static func register(console: CheatConsole, service: CaveService, view: CaveView, get_player: Callable) -> void:
	console.register(&"cave_list", "List this pit's hidden caves and their chests",
		func(_args: PackedStringArray) -> String:
			return "\n".join(service.debug_lines()))
	console.register(&"cave_goto", "cave_goto <n>: stand next to cave n's chest",
		func(args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call() as PlayerController
			var index: int = args[0].to_int() if not args.is_empty() else 0
			if player == null or index < 0 or index >= service.caves.size():
				return "no player or no cave %d (%d caves)" % [index, service.caves.size()]
			var chest: Vector3 = service.caves[index]["chest"]
			player.teleport_to(view.to_global(chest + Vector3(0.9, 0.05, 0.0)))
			return "in cave %d (layer %d)" % [index, service.caves[index]["layer"]])
	console.register(&"cave_open", "cave_open <n>: open cave n's chest from anywhere",
		func(args: PackedStringArray) -> String:
			var index: int = args[0].to_int() if not args.is_empty() else 0
			service.request_open(index)
			return "open: %s" % str(service.opened.get(index, "not yet")))
