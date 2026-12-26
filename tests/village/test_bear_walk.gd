extends TestCase
## Bears walk without sliding (BearGait, BUGS B-060): a paw on the ground
## stays put at any speed, on corners and at a low frame rate, and the feet end
## up under the bear when it stops. Also: bears turn smoothly, face the ladder
## they climb, and the Tripo bear's legs and
## arms move.

const SLIDE: float = 0.001


func test_planted_paws_stay_put() -> void:
	for speed: float in [0.8, 1.6, 2.4, 4.0]:
		for fps: float in [30.0, 60.0, 144.0]:
			var gait: BearGait = BearGait.new(0.17, 0.5, 0.12)
			var at: Transform3D = Transform3D(Basis(Vector3.UP, 0.7), Vector3(3.0, 1.0, -2.0))
			var worst: float = 0.0
			var steps: int = 0
			var before: Array[Vector3] = []
			var was_down: Array[bool] = [true, true]
			gait.step(at, 1.0 / fps)
			for i: int in roundi(3.0 * fps):
				at.origin += at.basis.z * speed / fps
				gait.step(at, 1.0 / fps)
				var now: Array[Vector3] = [at * gait.feet[0], at * gait.feet[1]]
				for f: int in 2:
					var down: bool = gait.feet[f].y <= 0.0
					if down and was_down[f] and not before.is_empty():
						worst = maxf(worst, now[f].distance_to(before[f]))
					steps += 1 if down and not was_down[f] else 0
					was_down[f] = down
				before = now
			check(worst < SLIDE, "no slide at %.1f m/s, %d FPS (%.4f m)" % [speed, fps, worst])
			check_near(steps, 3.0 / gait.cycle(speed) * 2.0, 2.0, "it takes steps at %.1f m/s, %d FPS" % [speed, fps])


func test_feet_come_home_when_it_stops() -> void:
	var gait: BearGait = BearGait.new(0.17, 0.5, 0.12)
	var at: Transform3D = Transform3D.IDENTITY
	for i: int in 47:
		at.origin.z += 0.04
		gait.step(at, 1.0 / 60.0)
	at.basis = Basis(Vector3.UP, PI * 0.5)
	for i: int in 60:
		gait.step(at, 1.0 / 60.0)
	for f: int in 2:
		check(gait.feet[f].distance_to(gait.home(f)) <= BearGait.SETTLE_DISTANCE, "foot %d stands under the bear again" % f)
	at.origin.x += 30.0
	gait.step(at, 1.0 / 60.0)
	check(gait.feet[0].is_equal_approx(gait.home(0)), "a bear put somewhere else takes its feet along")


func test_bear_turns_smoothly() -> void:
	var bear: PolarBear = PolarBear.new()
	tree.root.add_child(bear)
	bear.face(Vector3.RIGHT)
	check_near(bear.rotation.y, PI * 0.5, 0.001, "a new bear faces the right way at once")
	await wait_frames(2)
	bear.face(Vector3.LEFT)
	check_near(bear.rotation.y, PI * 0.5, 0.001, "it doesn't snap round")
	for i: int in 120:
		await wait_frames(1)
		if absf(angle_difference(bear.rotation.y, -PI * 0.5)) < 0.01:
			break
	check(absf(angle_difference(bear.rotation.y, -PI * 0.5)) < 0.01, "but it gets there")
	bear.free()


func test_faces_the_ladder_up_and_down() -> void:
	var config: WorkerConfig = load("res://data/workers/worker_config.tres") as WorkerConfig
	var yaw: float = 0.5
	var wall: Vector3 = -Vector3(sin(yaw), 0.0, cos(yaw))
	for down: bool in [false, true]:
		var a: Vector3 = Vector3(0.0, 3.0 if down else 0.0, 0.0)
		var b: Vector3 = Vector3(0.0, 0.0 if down else 3.0, 0.0)
		var walk: Dictionary = {"path": PackedVector3Array([a - wall, a, b]), "climbs": [{"point": 1, "yaw": yaw}]}
		var start: float = 1.0 / config.walk_speed
		var pose: Array = WorkerHaul.walk_pose(config, walk, start + 1.0)
		check(pose[2] as bool, "it is climbing")
		check(((pose[1] as Vector3) - (pose[0] as Vector3)).is_equal_approx(wall), "it looks at the ladder")
		check(not (WorkerHaul.walk_pose(config, walk, start + 60.0)[2] as bool), "at the end it stands, not climbs")


func _trader() -> PolarBear:
	var village: VillageConfig = load("res://data/village/village_config.tres") as VillageConfig
	var bear: PolarBear = PolarBear.new()
	bear.model_scale = village.bear_model_scale
	bear.wear(BearSkin.Wear.TRADER)
	tree.root.add_child(bear)
	return bear


func test_trader_legs_move() -> void:
	var bear: PolarBear = _trader()
	var bones: BearSkin = bear.find_children("*", "Skeleton3D", true, false)[0] as BearSkin
	bear.pose = PolarBear.Pose.WALK
	var apart: float = 0.0
	for i: int in 90:
		bear.position.z += 0.025
		await wait_frames(1)
		apart = maxf(apart, absf(bones.get_bone_pose(BearSkin.PAWS[0]).origin.z - bones.get_bone_pose(BearSkin.PAWS[1]).origin.z))
	check(apart > 0.2, "its paws step apart (%.2f m)" % apart)
	bear.free()


func test_trader_arms_move_in_every_pose() -> void:
	var bear: PolarBear = _trader()
	var bones: BearSkin = bear.find_children("*", "Skeleton3D", true, false)[0] as BearSkin
	for pose: PolarBear.Pose in [PolarBear.Pose.HANG, PolarBear.Pose.BUILD, PolarBear.Pose.CLIMB, PolarBear.Pose.WALK]:
		bear.pose = pose
		var low: Array[Vector3] = [Vector3.INF, Vector3.INF]
		var high: Array[Vector3] = [-Vector3.INF, -Vector3.INF]
		for i: int in 120:
			bear.position += Vector3(0.0, 0.02, 0.0) if pose == PolarBear.Pose.CLIMB else Vector3(0.0, 0.0, 0.027) if pose == PolarBear.Pose.WALK else Vector3.ZERO
			await wait_frames(1)
			if i < 40:
				continue  # still changing pose
			for side: int in 2:
				var paw: Vector3 = bones.get_bone_global_pose(BearSkin.LOWER[side]) * (BearSkin.joint(BearSkin.HAND, side) - BearSkin.joint(BearSkin.ELBOW, side))
				low[side] = low[side].min(paw)
				high[side] = high[side].max(paw)
		for side: int in 2:
			check((high[side] - low[side]).length() > 0.1, "arm %d moves in pose %d (%.2f m)" % [side, pose, (high[side] - low[side]).length()])
			if pose == PolarBear.Pose.HANG:
				check(low[side].y > 1.4, "it waves with its paws up")
	bear.free()


func test_trader_arms_have_no_loose_fur() -> void:
	var bear: PolarBear = _trader()
	var bones: BearSkin = bear.find_children("*", "Skeleton3D", true, false)[0] as BearSkin
	var arrays: Array = (load(BearSkin.FOLDER + "bear_body.res") as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ties: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var pulls: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var furthest: float = 0.0
	for i: int in points.size():
		var on_arm: float = 0.0
		for k: int in 4:
			on_arm += pulls[i * 4 + k] if ties[i * 4 + k] >= BearSkin.UPPER[0] and ties[i * 4 + k] <= BearSkin.TWIST[1] else 0.0
		if on_arm > 0.99:
			var side: int = 0 if points[i].x < 0.0 else 1
			var elbow: Vector3 = BearSkin.joint(BearSkin.ELBOW, side)
			var upper: Vector3 = Geometry3D.get_closest_point_to_segment(points[i], BearSkin.joint(BearSkin.SHOULDER, side), elbow)
			var lower: Vector3 = Geometry3D.get_closest_point_to_segment(points[i], elbow, BearSkin.joint(BearSkin.HAND, side))
			furthest = maxf(furthest, minf(points[i].distance_to(upper), points[i].distance_to(lower)))
	check(furthest < 0.24, "the fur stays close to the arm (%.2f m)" % furthest)
	var jump: float = 0.0
	await wait_frames(20)  # the frame that loads the bear is long
	for pose: PolarBear.Pose in [PolarBear.Pose.HANG, PolarBear.Pose.BUILD, PolarBear.Pose.CLIMB, PolarBear.Pose.STAND]:
		bear.pose = pose
		var last: Array[Quaternion] = []
		for i: int in 90:
			bear.position.y += 0.02 if pose == PolarBear.Pose.CLIMB else 0.0
			await wait_frames(1)
			var now: Array[Quaternion] = []
			for bone: int in [BearSkin.TWIST[0], BearSkin.TWIST[1], BearSkin.UPPER[0], BearSkin.UPPER[1]]:
				now.append(bones.get_bone_pose_rotation(bone))
				if not last.is_empty():
					jump = maxf(jump, now[-1].angle_to(last[now.size() - 1]))
			last = now
	check(jump < 0.6, "the arms never snap round (%.2f rad in a frame)" % jump)
	bear.free()
