class_name MachineCheats
## Console commands for the pit machines. Registered by the pit level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, machines: MachineService, upgrades: UpgradeService) -> void:
	console.register(&"give_machines", "Own the bucket lift and the ice compactor",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			upgrades.host_unlock(machines.config.lift_upgrade)
			upgrades.host_unlock(machines.config.compactor_upgrade)
			return "lift and compactor unlocked (C places the compactor)")
	console.register(&"ladders_clear", "Take down every ladder",
		func(_args: PackedStringArray) -> String:
			for i: int in range(machines.ladders.size() - 1, -1, -1):
				machines.request_remove_ladder(i)
			return "ladders removed")
	console.register(&"bucket_send", "Load your pack into the bucket (works anywhere, for testing)",
		func(_args: PackedStringArray) -> String:
			machines.request_load_bucket()
			return "requested")
