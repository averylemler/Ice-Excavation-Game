class_name AutomationKinds
## The automation machines that are built from blueprints (Avery): the Ice
## Robot, the Hopper, the Block Compactor, the Trading Chute, the line
## machines (Belt Splitter, Sorter, Storage Silo, Ice Polisher) and conveyor belts. Makes
## one BlueprintKind for each from AutomationConfig's numbers and the
## services that own the built machines. Called once by the level.
## Must NOT hold game state.

## A machine keeps at least this far (m, centre to centre) from other machines and their blueprints.
const MACHINE_GAP: float = 2.2
## Blueprint kind -> LineMachineList kind.
const LINE_KINDS: Dictionary[StringName, String] = {&"splitter": LineMachineList.SPLITTER,
	&"sorter": LineMachineList.SORTER, &"silo": LineMachineList.SILO, &"polisher": LineMachineList.POLISHER}


## Registers every automation kind with `blueprints`.
static func register(blueprints: BlueprintService, hopper: HopperService, conveyor: ConveyorService,
		robots: RobotService, line_machines: LineMachineService) -> void:
	var config: AutomationConfig = conveyor.config
	var shop: String = "Buy it in the tool shop first."
	var h: BlueprintKind = _machine(&"hopper", "Hopper", config.hopper_build_litres, config)
	h.unlocked = hopper.has_hopper
	h.locked_text = shop
	h.built_count = func() -> int: return hopper.hoppers.size()
	h.build = func(a: Vector3, _b: Vector3, yaw: float) -> void: hopper.host_build(a, yaw)
	h.model = func(_a: Vector3, _b: Vector3) -> Node3D: return AutomationModels.hopper()
	var c: BlueprintKind = _machine(&"compactor", "Block Compactor", config.compactor_build_litres, config)
	c.unlocked = conveyor.has_line
	c.locked_text = shop
	c.built_count = func() -> int: return conveyor.compactors.size()
	c.build = func(a: Vector3, _b: Vector3, yaw: float) -> void: conveyor.host_build_compactor(a, yaw)
	c.model = func(_a: Vector3, _b: Vector3) -> Node3D: return AutomationModels.compactor()
	var t: BlueprintKind = _machine(&"chute", "Trading Chute", config.chute_build_litres, config)
	t.unlocked = conveyor.has_chute
	t.locked_text = shop
	t.built_count = func() -> int: return conveyor.chutes.size()
	t.build = func(a: Vector3, _b: Vector3, yaw: float) -> void: conveyor.host_build_chute(a, yaw)
	t.model = func(_a: Vector3, _b: Vector3) -> Node3D: return AutomationModels.chute()
	var kinds: Array[BlueprintKind] = [h, c, t]
	for id: StringName in LINE_KINDS:
		kinds.append(_line_machine(id, LINE_KINDS[id], line_machines))
	for k: BlueprintKind in kinds:
		k.refusal = func(a: Vector3, _b: Vector3) -> String:
			return _machine_refusal(a, hopper, conveyor, line_machines, blueprints)
		blueprints.register_kind(k)
	blueprints.register_kind(_belt(config, conveyor))
	blueprints.register_kind(_robot(config, robots))


# Ice Robots stand on the ice inside the pit. Free: the shop sold the robot.
static func _robot(config: AutomationConfig, robots: RobotService) -> BlueprintKind:
	var k: BlueprintKind = BlueprintKind.new()
	k.id = &"robot"
	k.title = "Ice Robot"
	k.litres = config.robot_build_litres
	k.limit = robots.robot_limit
	k.unlocked = func() -> bool: return robots.robot_limit() > 0
	k.built_count = func() -> int: return robots.robots.size()
	k.fit = func(aim: BlueprintAim) -> Dictionary:
		var at: Vector3 = robots.start_point(aim.pos)
		return BlueprintAim.spot(at, at, aim.yaw)
	k.refusal = func(a: Vector3, _b: Vector3) -> String: return robots.place_refusal(a)
	k.build = func(a: Vector3, _b: Vector3, _yaw: float) -> void: robots.host_build(a)
	k.model = func(_a: Vector3, _b: Vector3) -> Node3D:
		var root: Node3D = AutomationModels.robot(config.bore_radius)
		root.add_child(AutomationModels.tripod())
		return root
	return k


static func _machine(id: StringName, title: String, litres: float, config: AutomationConfig) -> BlueprintKind:
	var k: BlueprintKind = BlueprintKind.new()
	k.id = id
	k.title = title
	k.litres = litres
	k.first_price = config.machine_first_price
	k.price_step = config.machine_price_step
	k.max_count = config.max_machines_per_kind
	k.size = AutomationModels.COMPACTOR_SIZE
	return k


static func _line_machine(id: StringName, kind: String, service: LineMachineService) -> BlueprintKind:
	var config: AutomationConfig = service.config
	var litres: float = {LineMachineList.SPLITTER: config.splitter_build_litres, LineMachineList.SORTER: config.sorter_build_litres,
		LineMachineList.SILO: config.silo_build_litres, LineMachineList.POLISHER: config.polisher_build_litres}[kind]
	var k: BlueprintKind = _machine(id, LineMachineList.TITLES[kind], litres, config)
	k.unlocked = service.has_kind.bind(kind)
	k.built_count = service.count_of.bind(kind)
	k.build = func(a: Vector3, _b: Vector3, yaw: float) -> void: service.host_build(kind, a, yaw)
	k.model = func(_a: Vector3, _b: Vector3) -> Node3D: return LineMachineModels.build(kind)
	k.size = LineMachineModels.size_of(kind)
	return k


static func _belt(config: AutomationConfig, conveyor: ConveyorService) -> BlueprintKind:
	var k: BlueprintKind = BlueprintKind.new()
	k.id = &"belt"
	k.title = "Conveyor belt"
	k.is_run = true
	k.litres = config.belt_build_litres_per_metre
	k.price_per_metre = config.belt_price_per_metre
	k.max_count = config.max_belts
	k.unlocked = conveyor.has_line
	k.locked_text = "Buy Conveyor Belts in the tool shop first."
	k.built_count = func() -> int: return conveyor.belts.size()
	k.build = func(a: Vector3, b: Vector3, _yaw: float) -> void: conveyor.host_build_belt(a, b)
	k.model = func(a: Vector3, b: Vector3) -> Node3D: return AutomationModels.belt(a, b, false, 0.0)
	k.refusal = func(a: Vector3, b: Vector3) -> String:
		var length: float = AutomationLine.flat_distance(a, b)
		if length < config.belt_min_length - 0.001 or length > config.belt_max_length + 0.001:
			return "A belt is %.1f to %.0f m long." % [config.belt_min_length, config.belt_max_length]
		for at: Vector3 in [a, b, (a + b) * 0.5]:
			var why: String = conveyor.belt_refusal(at)
			if why != "":
				return why
		return ""
	return k


# Machines stand on the snow outside the rim, not on top of each other.
static func _machine_refusal(at: Vector3, hopper: HopperService, conveyor: ConveyorService,
		line_machines: LineMachineService, blueprints: BlueprintService) -> String:
	var why: String = hopper.yard_refusal(at)
	if why != "":
		return why
	var taken: Array[Vector3] = []
	for m: Dictionary in hopper.hoppers + conveyor.compactors + conveyor.chutes + line_machines.machines:
		taken.append(m["pos"])
	for bp: Dictionary in blueprints.blueprints:
		if not blueprints.kind(bp["kind"] as StringName).is_run:
			taken.append(bp["a"])
	if conveyor.store_pos != Vector3.INF:
		taken.append(conveyor.store_pos)
	for p: Vector3 in taken:
		if AutomationLine.flat_distance(p, at) < MACHINE_GAP:
			return "Too close to another machine. Leave a little room."
	return ""
