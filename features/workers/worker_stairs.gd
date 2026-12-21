class_name WorkerStairs
## A digger bear's staircase of ladders (Avery: "Digger bears should dig in a
## pattern that allows bears and players to go up and down easily ... not
## just dig straight down"; "Make it a staircase of steps. Maybe a staircase
## of ladders would be more efficient"). A ladder climbs 1 m in 0.8 s, steps
## (0.5 m up per 0.9 m across) take 1.6 s, so ladders win. The bore goes
## down in stages stair_stage_height tall; each stage's centre moves
## stair_shift across, turning a quarter each time (centre, east, north,
## west, south, east, ...), so the floor of the stage above is left as a
## landing beside the next one. The digger stands a ladder in each finished
## stage, from its floor up onto the landing (or the top of the ice).
## Bites are balls, not the Ice Robot's tall capsule, so they never cut into
## the landing above. Positions are pit space. Pure functions, no nodes.
## Must NOT change ice or game state.

const TURNS: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]


## Which stage (0 = the top one) a bore started at `top` is in at `dig_y`.
static func stage_at(config: WorkerConfig, top: float, dig_y: float) -> int:
	return maxi(0, floori((top - dig_y) / config.stair_stage_height + 0.001))


## Where stage `stage` of the staircase around `centre` is dug (pit x, z).
static func stage_spot(config: WorkerConfig, centre: Vector2, stage: int) -> Vector2:
	if stage <= 0:
		return centre
	return centre + TURNS[(stage - 1) % TURNS.size()] * config.stair_shift


## Where the digger bites at `dig_y` in a staircase from `top` around `centre`.
static func spot_at(config: WorkerConfig, centre: Vector2, top: float, dig_y: float) -> Vector2:
	return stage_spot(config, centre, stage_at(config, top, dig_y))


## Pit-space height where stage `stage` starts (its top; the floor of the
## stage above it).
static func stage_top(config: WorkerConfig, top: float, stage: int) -> float:
	return top - stage * config.stair_stage_height


## The cut that takes a stair stage from `dig_y` down a bite at `spot`: a
## ball bore_radius wide whose lowest point is the new bottom, so it reaches
## at most 2 * bore_radius up (less than a stage). ROBOT_TIER like a robot.
static func bite_op(dig: AutomationConfig, spot: Vector2, dig_y: float) -> CarveOp:
	var r: float = dig.bore_radius
	var bottom: float = dig_y - dig.bite_depth
	var op: CarveOp = CarveOp.create(Vector3(spot.x, bottom + r, spot.y), r, dig.bore_roughness, 0, 0.0, 0.0)
	op.tier = CarveOp.ROBOT_TIER
	return op


## The ladder for finished stage `stage` (pit space): its foot on the
## stage's floor `floor_y`, against the wall below the landing it climbs to
## (the stage above, or for the top stage the side facing `toward`, pit x, z),
## {"foot": Vector3, "yaw": float, "height": float}. `ladder_offset` and
## `top_extra` are MachineConfig's.
static func ladder(config: WorkerConfig, centre: Vector2, top: float, stage: int, floor_y: float, toward: Vector2,
		ladder_offset: float, top_extra: float) -> Dictionary:
	var spot: Vector2 = stage_spot(config, centre, stage)
	var up_to: Vector2 = stage_spot(config, centre, stage - 1) if stage > 0 else toward
	var dir: Vector2 = up_to - spot
	dir = dir.normalized() if dir.length() > 0.01 else Vector2(1.0, 0.0)
	var reach: float = maxf(config.dig.bore_radius - ladder_offset - config.ladder_wall_gap, 0.0)
	var foot: Vector2 = spot + dir * reach
	return {"foot": Vector3(foot.x, floor_y, foot.y), "yaw": atan2(-dir.x, -dir.y),
		"height": stage_top(config, top, stage) - floor_y + top_extra}


## Where a digger at `spot` (pit x, z) digging at pit height `dig_y` stands:
## dig_y if there is ice right under its next bite, else the floor below (it
## climbs down into the air a player dug, or a tunnel it broke into), or the
## lowest a bear digs if the column is open all the way.
static func settle(config: WorkerConfig, terrain: PitTerrain, pit: PitConfig, spot: Vector2, dig_y: float) -> float:
	var below: float = dig_y - config.dig.bite_depth - config.path_scan_step
	if terrain.sample(Vector3(spot.x, below, spot.y)) < 0.0:
		return dig_y
	var floor_y: float = terrain.floor_height(spot.x, spot.y, below)
	return floor_y if floor_y >= 0.0 else RobotBore.bottom_y(pit, config.dig)
