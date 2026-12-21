class_name WorkerBuilds
extends RefCounted
## What bears stand in the pit, through the systems that own them: ladders
## (MachineService.host_place_bear_ladder) where a hauler or digger climbs
## and in each finished stage of a digger's staircase (WorkerStairs), and
## support beams under deep ice roofs (CaveInService.host_place_bear_beam).
## Owned by WorkerService. Host only. Changes no worker state.

var _workers: WorkerService = null
var _terrain: PitTerrain = null


## The service (its numbers and the bear shop) and the pit's ice.
func setup(workers: WorkerService, terrain: PitTerrain) -> void:
	_workers = workers
	_terrain = terrain


## HOST ONLY. A bear on `walk` (WorkerHaul) stands each new ladder it has
## reached (`reached` climbs) that isn't up yet.
func host_stand_ladders(walk: Dictionary, reached: int) -> void:
	assert(Net.is_host())
	var climbs: Array = walk["climbs"]
	while (walk["placed"] as int) < reached:
		var climb: Dictionary = climbs[walk["placed"]]
		walk["placed"] = (walk["placed"] as int) + 1
		var foot: Vector3 = climb["foot"]
		if climb["new"] and GameSession.machines != null:
			GameSession.machines.host_place_bear_ladder(foot, climb["yaw"] as float, climb["height"] as float)


## HOST ONLY. Stands the ladder of finished stair stage `stage` (its floor at
## pit height `floor_y`) of the staircase around `centre` from `top` (pit
## space), so bears and players can climb out (WorkerStairs.ladder), unless
## the stage is shallow enough to step out of.
func host_stair_ladder(centre: Vector2, top: float, stage: int, floor_y: float) -> void:
	assert(Net.is_host())
	var machines: MachineService = GameSession.machines
	if machines == null:
		return
	var camp: Vector3 = _terrain.to_local(_workers.shop_world())
	var ladder: Dictionary = WorkerStairs.ladder(_workers.config, centre, top, stage, floor_y, Vector2(camp.x, camp.z),
		machines.config.ladder_offset, machines.config.ladder_top_extra)
	var foot: Vector3 = ladder["foot"]
	var height: float = ladder["height"]
	if height - machines.config.ladder_top_extra <= _workers.config.path_max_step:
		return  # shallow enough to step out of
	machines.host_place_bear_ladder(_terrain.to_global(foot), ladder["yaw"] as float, height)


## HOST ONLY. Where a bore opens at `mouth` (world) under a deep, unbraced
## ice roof (a tunnel or cave, CaveInService.at_risk), a digger stands a
## support beam beside the hole first. True if it stood one.
func host_brace(mouth: Vector3) -> bool:
	assert(Net.is_host())
	var cave_ins: CaveInService = GameSession.cave_ins
	if cave_ins == null or not cave_ins.at_risk(mouth):
		return false
	var toward: Vector3 = _workers.shop_world() - mouth
	var side: Vector3 = Vector3(toward.z, 0.0, -toward.x).normalized() if Vector2(toward.x, toward.z).length() > 0.01 else Vector3.RIGHT
	return cave_ins.host_place_bear_beam(mouth + side * (_workers.config.dig.bore_radius + 0.4))
