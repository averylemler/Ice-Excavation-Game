extends SpeedScenario
## A working ice factory seen from beside it: a hopper feeding a silo, sorter,
## compactors, splitter, polisher and chutes by belt, three Ice Robots
## (sped up, so each bites every few seconds) and bears that dig, haul and carve.

const FEED_STEPS: int = 120
const ROBOT_SPOTS: Array[Vector2] = [Vector2(-9, 3), Vector2(-11, -2), Vector2(-8, -7)]
const BEARS: PackedStringArray = ["artist", "digger", "digger", "hauler", "hauler", "hauler"]

var _middle: Vector3 = Vector3.ZERO


func set_up() -> void:
	for line: String in ["give_automation", "give_line_machines", "robot_speed 8"]:
		rig.cheat(line)
	_build_line()
	for spot: Vector2 in ROBOT_SPOTS:
		GameSession.robots.host_build(_on_ice(spot))
	for i: int in BEARS.size():
		rig.cheat("bear_hire")
		rig.cheat("bear_role %d %s" % [i + 1, BEARS[i]])
	_feed()
	await rig.frames(120)  # belts fill, bears set out


func step(index: int) -> void:
	rig.look_at(_middle)
	if index % FEED_STEPS == 0:
		_feed()


func tear_down() -> void:
	rig.cheat("robot_speed 1")


func _feed() -> void:
	var layers: Array[PitLayer] = GameSession.pit.config.layers
	GameSession.line_machines.host_arrive("b:1", IceLoad.loose(800.0, 800.0 * layers[4].value_multiplier))
	GameSession.line_machines.host_arrive("b:1", IceLoad.loose(600.0, 600.0))


func _on_ice(from_camp: Vector2) -> Vector3:
	var camp: Vector2 = GameSession.pit.config.camp_center
	return rig.terrain.to_global(Vector3(camp.x + from_camp.x, rig.terrain.surface_y(), camp.y + from_camp.y))


# hopper -> silo -> sorter -> two compactors -> splitter / polisher -> chutes,
# on the snow past the rim beside the bear shop.
func _build_line() -> void:
	var pit: PitConfig = GameSession.pit.config
	var centre: Vector2 = PitOutline.centre(pit)
	var shop: Vector3 = GameSession.workers.shop_world()
	var angle: float = atan2(shop.z - centre.y, shop.x - centre.x) - 0.3
	var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
	var side: Vector3 = -out.cross(Vector3.UP)
	var y: float = rig.terrain.to_global(Vector3.UP * rig.terrain.surface_y()).y
	var base: Vector3 = Vector3(centre.x, y, centre.y) + out * (PitOutline.radius_at(pit, angle) + 6.0)
	var yaw: float = atan2(out.x, out.z)
	var silo: Vector3 = base + side * 5.0
	var sorter: Vector3 = base + side * 10.0
	var compactor_a: Vector3 = sorter + side * 5.0
	var compactor_b: Vector3 = sorter + out * 5.0
	var splitter: Vector3 = compactor_a + side * 5.0
	var polisher: Vector3 = compactor_b + side * 5.0
	var chute_a: Vector3 = splitter + side * 4.0 + out * 2.0
	var chute_b: Vector3 = splitter + side * 4.0 - out * 2.0
	GameSession.hopper.host_build(base, yaw)
	var machines: LineMachineService = GameSession.line_machines
	machines.host_build(LineMachineList.SILO, silo, yaw)
	machines.host_build(LineMachineList.SORTER, sorter, yaw)
	machines.host_build(LineMachineList.SPLITTER, splitter, yaw)
	machines.host_build(LineMachineList.POLISHER, polisher, yaw)
	var conveyor: ConveyorService = GameSession.conveyor
	for at: Vector3 in [compactor_a, compactor_b]:
		conveyor.host_build_compactor(at, yaw)
	for at: Vector3 in [chute_a, chute_b]:
		conveyor.host_build_chute(at, yaw)
	for pair: Array in [[base, silo], [silo, sorter], [sorter, compactor_a], [sorter, compactor_b],
			[compactor_a, splitter], [compactor_b, polisher], [splitter, chute_a], [splitter, chute_b]]:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		conveyor.host_build_belt(AutomationLine.port(a, b, 1.0), AutomationLine.port(b, a, 1.0))
	_middle = base + side * 11.0 + Vector3.UP
	rig.player.teleport_to(base + side * 11.0 - out * 5.0 + Vector3.UP * 0.2)
