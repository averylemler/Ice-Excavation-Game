class_name InventoryCheats
## Console commands for the pack. Registered by the level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, inventory: InventoryService) -> void:
	console.register(&"fill_pack", "Fill your pack to capacity",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			inventory.host_add_ice(Net.local_peer_id(), inventory.get_capacity())
			return "pack %.1f L" % inventory.get_litres(Net.local_peer_id()))
