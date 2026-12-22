class_name PitPlayerGear
## Gives the local player the pit's hand-held gear: the rescue
## tether. Called by levels/pit_site.gd when the local player spawns.
## Must NOT contain gameplay rules; each piece talks to its own service.


## Adds the gear nodes under `player`. Tether messages go to `show_message`.
static func attach(player: PlayerController, machines: MachineService, spawn_point: Node3D,
		show_message: Callable) -> void:
	var tether: Tether = Tether.new()
	tether.name = "Tether"
	player.add_child(tether)
	tether.bind(machines, player, spawn_point, machines.surface_world_y)
	tether.message.connect(show_message)
