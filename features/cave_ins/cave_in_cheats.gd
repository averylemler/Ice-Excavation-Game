class_name CaveInCheats
## Console commands for cave-ins and support beams. Registered by the level (PitSiteHazards).


## Adds this system's commands to the console.
static func register(console: CheatConsole, service: CaveInService, get_player: Callable) -> void:
	console.register(&"cave_in", "Start a cave-in over yourself now (host)",
		func(_args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call() as PlayerController
			if player == null or not Net.is_host():
				return "host only, needs a player"
			service.host_start_cave_in(Net.local_peer_id(), player.global_position)
			return "the roof creaks...")
	console.register(&"cave_in_risk", "Would a cave-in be possible where you stand?",
		func(_args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call() as PlayerController
			if player == null:
				return "no player"
			var at: Vector3 = player.global_position
			return "risk %s: depth %.1f m, roof %.2f m, braced %s" % [service.at_risk(at), -at.y,
				service.roof_above(at, service.config.roof_height), service.is_braced(at)])
	console.register(&"cave_ins_off", "No cave-ins (on/off)",
		func(_args: PackedStringArray) -> String:
			service.disabled = not service.disabled
			return "cave-ins off" if service.disabled else "cave-ins on")
	console.register(&"beams_clear", "Take down every support beam (host)",
		func(_args: PackedStringArray) -> String:
			for i: int in service.beams.size():
				service.request_remove_beam(0)
			return "beams cleared")
