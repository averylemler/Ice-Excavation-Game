class_name CarveBrush
extends RefCounted
## The shape of one chip: a sphere whose radius is wobbled by seeded noise,
## so every chip is irregular and organic instead of a cube or a perfect ball.
## Pure math, no nodes, no state. Same op in = same shape out, on every PC.

## How "lumpy" the wobble is (higher = more, smaller lumps).
const NOISE_FREQUENCY: float = 1.6

var _noise: FastNoiseLite = FastNoiseLite.new()
var _op: CarveOp = null


## Prepares the brush for one op (sets the noise seed).
func setup(op: CarveOp) -> void:
	_op = op
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.seed = op.seed
	_noise.frequency = NOISE_FREQUENCY
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 1  # 2 octaves left thin slivers (Avery playtest)


## Largest distance from the centre the brush can ever reach.
func max_reach() -> float:
	return _op.radius * (1.0 + _op.roughness)


## Signed distance from point p to the brush surface: negative = inside the chip.
func distance(p: Vector3) -> float:
	var offset: Vector3 = p - _op.center
	var dist: float = offset.length()
	if dist < 0.00001:
		return -_op.radius
	var dir: Vector3 = offset / dist
	var wobble: float = _noise.get_noise_3dv(dir)  # roughly -1..1
	return dist - _op.radius * (1.0 + _op.roughness * wobble)


## The new value of a grid point that is `old` before a chip and `cut` (minus
## the chip's distance) inside it: max(old, cut), rounded over `k` metres where
## the two are close, so the crease between this chip and the dug surface
## next to it becomes a smooth fillet. Never less than max(old, cut), so a
## blend only ever removes ice. k <= 0 = plain max (hard edges).
static func blend_max(old: float, cut: float, k: float) -> float:
	var hard: float = maxf(old, cut)
	if k <= 0.0:
		return hard
	var h: float = maxf(k - absf(old - cut), 0.0) / k
	return hard + h * h * k * 0.25
