class_name MachineKinds
## The blueprint kinds for ladders and the ice compactor: free to place,
## built with ice from your pack. Called once by the level.
## Must NOT hold game state.


## Registers both kinds with `blueprints`.
static func register(blueprints: BlueprintService, machines: MachineService) -> void:
	var config: MachineConfig = machines.config
	var ladder: BlueprintKind = BlueprintKind.new()
	ladder.id = &"ladder"
	ladder.title = "Ladder"
	ladder.litres = config.ladder_build_litres
	ladder.max_count = config.max_ladders
	ladder.built_count = machines.player_ladder_count
	ladder.solid = false
	ladder.sign_height = 1.7
	ladder.fit = func(aim: BlueprintAim) -> Dictionary:
		# The rungs stand where you look; the foot spot is in front of them.
		var foot: Vector3 = aim.floor_point() - aim.forward() * config.ladder_offset
		return BlueprintAim.spot(foot, foot + Vector3.UP * maxf(machines.ladder_height(foot), config.ladder_min_height), aim.yaw)
	ladder.refusal = func(a: Vector3, _b: Vector3) -> String: return machines.ladder_refusal(a)
	ladder.build = func(a: Vector3, _b: Vector3, yaw: float) -> void: machines.host_build_ladder(a, yaw)
	ladder.model = func(a: Vector3, b: Vector3) -> Node3D:
		var root: Node3D = Node3D.new()
		var rungs: Node3D = Node3D.new()
		rungs.position.z = -config.ladder_offset
		root.add_child(rungs)
		Ladder.add_model(rungs, b.y - a.y, ShapeKit.mat(SupportBeam.WOOD))
		return root
	blueprints.register_kind(ladder)
	var press: BlueprintKind = BlueprintKind.new()
	press.id = &"ice_compactor"
	press.title = "Ice compactor"
	press.litres = config.compactor_build_litres
	press.max_count = 1  # one blueprint at a time; building it moves the compactor
	press.unlocked = machines.has_compactor
	press.solid = false
	press.fit = func(aim: BlueprintAim) -> Dictionary:
		var at: Vector3 = aim.floor_point()
		return BlueprintAim.spot(at, at, aim.yaw)
	press.build = func(a: Vector3, _b: Vector3, yaw: float) -> void: machines.host_build_compactor(a, yaw)
	press.model = func(_a: Vector3, _b: Vector3) -> Node3D:
		var root: Node3D = Node3D.new()
		MachineView.add_compactor_model(root, ShapeKit.mat(Color(0.3, 0.45, 0.6)), ShapeKit.mat(Color(0.6, 0.62, 0.65), 0.4))
		return root
	blueprints.register_kind(press)
