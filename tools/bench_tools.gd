extends SceneTree
## Measures litres of ice per swing for a range of chip radii, digging into the
## top of a block like a player would. Used to price the tool ladder
## (docs/DECISIONS.md "Tool ladder"). Run: godot --headless --path . -s res://tools/bench_tools.gd

const BLOCK: Vector3 = Vector3(1.5, 1.5, 1.5)
const SWINGS: int = 300


func _initialize() -> void:
	for cell: float in [0.04, 0.045]:
		for radius: float in [0.025, 0.03, 0.04, 0.05, 0.06, 0.09, 0.13, 0.18, 0.26, 0.36, 0.5]:
			print("cell %.3f radius %.3f: %.3f L per swing" % [cell, radius, _litres_per_swing(cell, radius)])
	quit()


func _litres_per_swing(cell: float, radius: float) -> float:
	var vol: IceVolume = IceVolume.new()
	vol.setup(BLOCK, cell, 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var total: float = 0.0
	var area: float = maxf(0.3, radius * 4.0)
	for i: int in SWINGS:
		var x: float = 0.75 + rng.randf_range(-area, area) * 0.5
		var z: float = 0.75 + rng.randf_range(-area, area) * 0.5
		var y: float = BLOCK.y
		while y > 0.0 and vol.sample(Vector3(x, y, z)) > 0.0:
			y -= cell * 0.25
		var center: Vector3 = Vector3(x, y, z) + Vector3.DOWN * radius * 0.35
		var res: IceCarveResult = vol.carve(CarveOp.create(center, radius, 0.25, i), 3.0, 3)
		total += res.total_litres()
	return total / SWINGS
