class_name WorkerFinds
## Which find a digger bear goes for, and how it digs one out (Avery: "they
## dig around the find but leave a cube of ice around the find, so the player
## can dig the find out themselves"). The plan is columns the bear bores one
## after the other (pit space): a shaft beside the find on the camp side,
## from the top of the ice to the find's bottom, then columns around and over
## the find's ice shell. Bites never cut a find's shell (CarveOp.ROBOT_TIER),
## so a block of ice stays around it. Pure functions, no nodes. Must NOT
## change game state.


## Index of the find nearest `from` (world) that isn't freed, isn't in
## `claimed`, and lies above the lowest a bear digs. -1 if there is none.
static func nearest(specimens: SpecimenService, terrain: PitTerrain, pit: PitConfig, dig: AutomationConfig,
		from: Vector3, claimed: Array[int]) -> int:
	var best: int = -1
	var best_d: float = INF
	var at: Vector3 = terrain.to_local(from)
	for i: int in specimens.finds.size():
		if claimed.has(i) or specimens.is_freed(i):
			continue
		var box: AABB = specimens.finds[i].bounds()
		if box.position.y < RobotBore.bottom_y(pit, dig) + 0.2 or box.end.y > terrain.surface_y() + 2.0:
			continue
		var d: float = at.distance_to(box.get_center())
		if d < best_d:
			best = i
			best_d = d
	return best


## The columns that dig out `find`: [{"spot": Vector2, "from": float, "to":
## float}] (pit space, from > to), the shaft first: a staircase of ladders
## (WorkerStairs), one column per stage, each also with "stair": int (its
## stage), "centre": Vector2 and "top": float (the staircase's). `shell` is the ice left
## around the find (AutomationConfig.find_shell), `toward` (world) the side
## the shaft goes (the camp).
static func plan(find: Specimen, terrain: PitTerrain, pit: PitConfig, config: WorkerConfig, shell: float,
		toward: Vector3) -> Array[Dictionary]:
	var box: AABB = find.bounds().grow(shell)
	var r: float = config.dig.bore_radius
	var centre: Vector2 = Vector2(box.get_center().x, box.get_center().z)
	var half: Vector2 = Vector2(box.size.x, box.size.z) * 0.5
	var local: Vector3 = terrain.to_local(toward)
	var dir: Vector2 = (Vector2(local.x, local.z) - centre)
	dir = dir.normalized() if dir.length() > 0.01 else Vector2(1.0, 0.0)
	var bottom: float = box.position.y + 0.1
	var shaft: Vector2 = centre + dir * (maxf(half.x, half.y) + r + config.stair_shift + 0.1)
	var top: float = RobotBore.start_y(terrain, shaft)
	var columns: Array[Dictionary] = []
	var stage: int = 0
	while WorkerStairs.stage_top(config, top, stage) > bottom:
		columns.append({"spot": WorkerStairs.stage_spot(config, shaft, stage), "from": WorkerStairs.stage_top(config, top, stage),
			"to": maxf(WorkerStairs.stage_top(config, top, stage + 1), bottom), "stair": stage, "centre": shaft, "top": top})
		stage += 1
	if columns.is_empty():
		columns.append({"spot": shaft, "from": top, "to": bottom, "stair": 0, "centre": shaft, "top": top})
	var ring: Vector2 = half + Vector2(r, r) * 0.8
	for side: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
			Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var spot: Vector2 = centre + side * ring
		if spot.distance_to(shaft) < r * 1.2 + config.stair_shift or PitOutline.distance(pit, spot.x, spot.y) > -0.5:
			continue
		columns.append({"spot": spot, "from": box.end.y + config.find_headroom, "to": bottom})
	columns.append({"spot": centre, "from": box.end.y + config.find_headroom + r, "to": box.end.y})
	return columns


## Where a digger on column `col` of `plan` at pit height `dig_y` stands
## and haulers meet it (pit space): in the stage of its staircase it is
## digging (or walking to), else at the bottom of the staircase.
static func stand_at(plan: Array, col: int, dig_y: float) -> Vector3:
	var at: Dictionary = plan[col]
	if at.has("stair"):
		var spot: Vector2 = at["spot"]
		return Vector3(spot.x, dig_y, spot.y)
	var last: Dictionary = plan[0]
	for column: Dictionary in plan:
		if column.has("stair"):
			last = column
	var bottom: Vector2 = last["spot"]
	return Vector3(bottom.x, last["to"] as float, bottom.y)
