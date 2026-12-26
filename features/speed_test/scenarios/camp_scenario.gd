extends SpeedScenario
## Standing on the camp deck in a fresh pit, turning once all the way round:
## what the game costs when nothing is going on.

const STEPS_PER_TURN: float = 480.0


func step(index: int) -> void:
	rig.look(TAU * index / STEPS_PER_TURN, -0.15)
