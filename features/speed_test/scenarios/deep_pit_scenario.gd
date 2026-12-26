extends SpeedScenario
## Walking and climbing about on the rough floor of a 5 m wide hole, 7 m down,
## into its walls and corners (BUGS B-006, B-033).

const ROOM: Vector2 = Vector2(28.0, 22.0)
const CHIP: float = 0.9
const TURN_STEPS: int = 45


func set_up() -> void:
	rig.stand_at(await rig.dig_room(ROOM, 2.5, 7.0, CHIP))


func step(index: int) -> void:
	if index % TURN_STEPS != 0:
		return
	rig.look(rig.random(0.0, TAU), rig.random(-0.6, 0.4))
	rig.walk(index % (TURN_STEPS * 3) == 0)


func tear_down() -> void:
	rig.stop_walking()
