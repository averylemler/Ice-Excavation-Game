class_name WorkerHaulSources
## The places hauler bears fetch ice from (WorkerHaulers.Kind: a digger's
## pile, a robot's bin, a hopper, the compactor's blocks, a loose block): is
## it still there, and where does a bear stand to load up. Pure reads.
## Must NOT change game state.


## True if source (`kind`, `index`) is still there.
static func exists(kind: int, index: int, workers: WorkerService, robots: RobotService) -> bool:
	match kind:
		WorkerHaulers.Kind.DIGGER:
			return index < workers.bears.size() and (workers.bears[index]["role"] as int) == WorkerService.Role.DIGGER
		WorkerHaulers.Kind.ROBOT:
			return index < robots.robots.size()
		WorkerHaulers.Kind.HOPPER:
			return GameSession.hopper != null and index < GameSession.hopper.hoppers.size()
		WorkerHaulers.Kind.BLOCKS:
			return GameSession.conveyor != null and index < GameSession.conveyor.compactors.size()
	return GameSession.blocks != null and GameSession.blocks.get_block(index) != null


## Where a hauler picks up from source (`kind`, `index`) (world).
static func pickup_world(kind: int, index: int, workers: WorkerService, robots: RobotService,
		terrain: PitTerrain) -> Vector3:
	match kind:
		WorkerHaulers.Kind.DIGGER:
			return workers.pickup_world(index)
		WorkerHaulers.Kind.ROBOT:
			return robots.robot_world(index)
		WorkerHaulers.Kind.HOPPER:
			return GameSession.hopper.front_world(index)
	if kind == WorkerHaulers.Kind.LOOSE:
		var block: IceBlock = GameSession.blocks.get_block(index)
		var box: AABB = block.bounds() if block != null else AABB()
		return terrain.to_global(Vector3(box.get_center().x, box.position.y, box.get_center().z))
	var c: Dictionary = GameSession.conveyor.compactors[index]
	var c_yaw: float = c["yaw"]
	return (c["pos"] as Vector3) + Basis(Vector3.UP, c_yaw) * Vector3(1.3, 0.0, 0.0)
