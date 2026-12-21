class_name SawCheats
## Console commands for saw lines and ice blocks. Registered by the level (PitSiteSawing).


## Adds this system's commands to the console.
static func register(console: CheatConsole, saws: SawService, get_player: Callable) -> void:
	console.register(&"saw_square", "Saw a square block out of the ice 1 m in front of you (host): saw_square [side m] [tool]",
		func(args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call() as PlayerController
			if player == null or not Net.is_host():
				return "host only, needs a player"
			var side: float = args[0].to_float() if args.size() > 0 else 0.5
			var tool: StringName = StringName(args[1]) if args.size() > 1 else &"hand_saw"
			var terrain: PitTerrain = GameSession.ice.block as PitTerrain
			var ahead: Vector3 = -player.camera.global_basis.z
			ahead.y = 0.0
			var at: Vector3 = terrain.to_local(player.global_position + ahead.normalized() * (1.0 + side * 0.5))
			var floor_y: float = terrain.floor_height(at.x, at.z, at.y + 1.5)
			if floor_y < 0.0:
				return "no ice in front of you"
			return describe(saws.host_saw_exact(square(Vector3(at.x, floor_y, at.z), side), Vector3.DOWN, tool)))
	console.register(&"saw_split", "Saw ice block <id> in half from above (host): saw_split <id> [tool]",
		func(args: PackedStringArray) -> String:
			var block: IceBlock = saws.blocks.get_block(args[0].to_int()) if args.size() > 0 else null
			if block == null or not Net.is_host():
				return "host only, needs a block id (see blocks_list)"
			var box: AABB = block.bounds()
			var mid: Vector3 = box.get_center()
			var top: float = box.end.y
			var line: PackedVector3Array = PackedVector3Array([Vector3(box.position.x, top, mid.z), Vector3(box.end.x, top, mid.z)])
			return describe(saws.host_saw_exact(line, Vector3.DOWN, StringName(args[1]) if args.size() > 1 else &"chainsaw",
					block.id)))
	console.register(&"blocks_list", "List the loose ice blocks (id, weight, where)",
		func(_args: PackedStringArray) -> String:
			var lines: PackedStringArray = PackedStringArray()
			for block: IceBlock in saws.blocks.blocks.values():
				lines.append("#%d %s at %s%s" % [block.id, IceWeight.text(block.litres), block.bounds().get_center().snapped(Vector3.ONE * 0.01),
					"" if saws.blocks.fits_a_pack(block.litres) else " (bigger than a pack)"])
			return "no blocks" if lines.is_empty() else "\n".join(lines))


## A closed square line of `side` m around pit-space `center` (flat, on its y).
static func square(center: Vector3, side: float) -> PackedVector3Array:
	var h: float = side * 0.5
	return PackedVector3Array([center + Vector3(-h, 0, -h), center + Vector3(h, 0, -h), center + Vector3(h, 0, h),
		center + Vector3(-h, 0, h), center + Vector3(-h, 0, -h)])


## One line about what a cut did.
static func describe(out: Dictionary) -> String:
	var made: Array[float] = out["new"]
	var parts: PackedStringArray = PackedStringArray()
	for litres: float in made:
		parts.append(IceWeight.text(litres))
	return "cut %.1f L, crumbs %.1f L, new blocks: %s" % [out["cut"], out["crumbs"], ", ".join(parts) if not parts.is_empty() else "none"]
