class_name WorkerSectors
## Where a digging bear works: the pit is split into sectors on a grid, and a
## bear takes the free one nearest the camp. Shared with anything else that
## digs a sector (an Ice Robot could use it later). Pure functions, no nodes.
## Must NOT change game state.


## Nearest sector centre (pit x, z) to the camp that a bore of `dig` may use,
## clear of `others`, with at least a metre of ice left to dig. Vector2.INF if none.
static func nearest_free(pit: PitConfig, dig: AutomationConfig, terrain: PitTerrain, others: Array[Vector2],
		step: float) -> Vector2:
	var best: Vector2 = Vector2.INF
	var best_d: float = INF
	var x: float = step * 0.5
	while x < pit.size_xz.x:
		var z: float = step * 0.5
		while z < pit.size_xz.y:
			var spot: Vector2 = Vector2(x, z)
			var d: float = spot.distance_to(pit.camp_center)
			if d < best_d and RobotBore.refuse_reason(pit, dig, spot, others) == "" \
					and RobotBore.start_y(terrain, spot) > RobotBore.bottom_y(pit, dig) + 1.0:
				best = spot
				best_d = d
			z += step
		x += step
	return best
