class_name RobotBore
## Math for an Ice Robot's bore: how fast it digs in each layer, the cut it
## makes for one bite (a vertical capsule that never cuts a find's ice shell),
## where it may stand and where it starts and stops. Positions are pit space.
## Pure functions, no nodes. Must NOT change ice or game state.


## Litres per second in ice worth `value_multiplier` (harder ice is slower).
static func rate(config: AutomationConfig, value_multiplier: float) -> float:
	return config.litres_per_second / pow(maxf(value_multiplier, 1.0), config.hardness_exponent)


## Nominal litres in one bite (a disc bore_radius wide and bite_depth tall).
static func bite_litres(config: AutomationConfig) -> float:
	return PI * config.bore_radius * config.bore_radius * config.bite_depth * 1000.0


## The cut that takes the bore from `dig_y` down to dig_y - bite_depth at
## (x, z) = `spot`. A capsule standing upright, its lowest point at the new
## bottom. Tier ROBOT_TIER: every layer, but never a find's shell. No impact,
## so it can't hurt a find. The seed is set by IceService.
static func bite_op(config: AutomationConfig, spot: Vector2, dig_y: float) -> CarveOp:
	var r: float = config.bore_radius
	var bottom: float = dig_y - config.bite_depth
	var op: CarveOp = CarveOp.create(Vector3(spot.x, bottom + r * 2.0, spot.y), r, config.bore_roughness, 0, 0.0, 0.0)
	op.length = r * 2.0
	op.axis = Vector3.DOWN
	op.tier = CarveOp.ROBOT_TIER
	return op


## Lowest bottom a robot digs to (pit-space y): just above the ice's underside.
static func bottom_y(pit: PitConfig, config: AutomationConfig) -> float:
	return pit.floor_y() + config.floor_leave


## Pit-space height of the first ice below the sky at (x, z) (mounds count),
## or the surface if the column is dug out all the way (the robot then starts
## at the surface and digs nothing until it reaches ice).
static func start_y(terrain: PitTerrain, spot: Vector2) -> float:
	var step: float = terrain.cell_size()
	var y: float = terrain.surface_y() + 3.0
	while y > 0.0:
		if terrain.sample(Vector3(spot.x, y, spot.y)) < 0.0:
			return y
		y -= step
	return terrain.surface_y()


## Why a robot can't stand at `spot` (pit space x, z), or "" if it can.
## `others` = the other robots' spots.
static func refuse_reason(pit: PitConfig, config: AutomationConfig, spot: Vector2, others: Array[Vector2]) -> String:
	var keep: float = config.bore_radius + config.rim_margin
	if PitOutline.distance(pit, spot.x, spot.y) > -keep:
		return "Put the robot on the ice inside the pit, away from the rim."
	if pit.camp_rect().grow(keep).has_point(spot):
		return "Not under the camp deck: the robot needs open sky above it."
	for other: Vector2 in others:
		if other.distance_to(spot) < keep * 2.0:
			return "Too close to another robot."
	return ""
