class_name IceCheats
## Console commands for the ice system. Registered by the level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, ice: IceService) -> void:
	console.register(&"ice_carve_test", "Fire a fixed carve at the top centre of the block (reproducible)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			var block: IceBlock = ice.block as IceBlock
			if block == null:
				return "single-block levels only (pit: use pit_carve_test)"
			var size: Vector3 = block.volume.block_size
			ice.host_carve_exact(CarveOp.create(Vector3(size.x * 0.5, size.y, size.z * 0.5), 0.12, 0.35, 12345))
			return "carved; litres left %.0f" % block.volume.total_litres())
