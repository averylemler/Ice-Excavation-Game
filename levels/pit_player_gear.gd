class_name PitPlayerGear
## Gives the local player the pit's hand-held gear: the machine placer
## (ladders, compactor), the rescue tether and the rappel placer. Called by
## levels/pit_site.gd when the local player spawns.
## Must NOT contain gameplay rules; each piece talks to its own service.


## Adds the gear nodes under `player`. Tether messages go to `show_message`.
## Returns the rappel placer (the level's `rappel_*` cheats use it).
static func attach(player: PlayerController, machines: MachineService, rappel: RappelService,
		spawn_point: Node3D, show_message: Callable) -> RappelPlacer:
	var placer: MachinePlacer = MachinePlacer.new()
	placer.name = "MachinePlacer"
	player.add_child(placer)
	placer.bind(machines, player)
	var tether: Tether = Tether.new()
	tether.name = "Tether"
	player.add_child(tether)
	tether.bind(machines, player, spawn_point, machines.surface_world_y)
	tether.message.connect(show_message)
	var rappel_placer: RappelPlacer = RappelPlacer.new()
	rappel_placer.name = "RappelPlacer"
	player.add_child(rappel_placer)
	rappel_placer.bind(rappel, player)
	return rappel_placer
