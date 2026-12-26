extends SpeedScenario
## Standing in the finished Bearville at night, every lamp lit, turning once
## all the way round.

const STEPS_PER_TURN: float = 480.0


func set_up() -> void:
	var caps: PackedInt32Array = GameSession.village.config.buildings_per_layer
	for i: int in GameSession.village.max_buildings():
		var grade: int = 0
		while grade < caps.size() - 1 and caps[grade] <= i:
			grade += 1  # the shallowest ice that may build number i
		rig.cheat("village_build 1 %d" % grade)
	rig.cheat("village_finish")
	rig.cheat("time night")
	rig.cheat("village_visit")
	await rig.frames(30)


func step(index: int) -> void:
	rig.look(TAU * index / STEPS_PER_TURN, 0.0)
