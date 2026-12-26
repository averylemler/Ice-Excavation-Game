class_name CarveBrush
extends RefCounted
## The shape of one chip: a sphere whose radius is wobbled by seeded noise,
## so every chip is irregular and organic instead of a cube or a perfect ball.
## Beam tools (op.length > 0) stretch it into a capsule along op.axis.
## Pure math, no nodes, no state. Same op in = same shape out, on every PC.

## How "lumpy" the wobble is (higher = more, smaller lumps).
const NOISE_FREQUENCY: float = 1.6
## How fast a beam's wobble changes along it (per chip radius travelled).
const BEAM_NOISE_SCALE: float = 0.5

## The wobble and the op it belongs to (read-only outside setup(); PitCutShape
## reads them in its per-point loop).
var noise: FastNoiseLite = FastNoiseLite.new()
var op: CarveOp = null


## Prepares the brush for one op (sets the noise seed).
func setup(p_op: CarveOp) -> void:
	op = p_op
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = op.seed
	noise.frequency = NOISE_FREQUENCY
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 1  # 2 octaves left thin slivers (Avery playtest)


## Largest distance from the centre the brush can ever reach.
func max_reach() -> float:
	return side_reach() + op.length * 0.5


## Largest distance from the beam's centre line (the centre for a ball).
func side_reach() -> float:
	return op.radius * (1.0 + op.roughness)


## Half size of a box around the centre that holds the whole chip.
func half_extent() -> Vector3:
	return op.axis.abs() * op.length * 0.5 + Vector3.ONE * side_reach()


## Distance from p to the beam's centre line (to the centre for a ball).
func axis_distance(p: Vector3) -> float:
	return p.distance_to(op.closest_on_axis(p))


## How far the wobble pattern moves per metre along a beam.
func along_scale() -> float:
	return BEAM_NOISE_SCALE / maxf(op.radius, 0.01)


## Signed distance from point p to the brush surface: negative = inside the chip.
func distance(p: Vector3) -> float:
	var on_axis: Vector3 = op.closest_on_axis(p)
	var offset: Vector3 = p - on_axis
	var dist: float = offset.length()
	if dist < 0.00001:
		return -op.radius
	var dir: Vector3 = offset / dist
	# Along a beam the wobble also changes with the distance along it, so the
	# walls are irregular instead of straight grooves.
	var along: Vector3 = (on_axis - op.center) * along_scale()
	var wobble: float = noise.get_noise_3dv(dir + along)  # roughly -1..1
	return dist - op.radius * (1.0 + op.roughness * wobble)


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
