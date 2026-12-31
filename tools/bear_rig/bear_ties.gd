extends RefCounted
## Facts about places on a bear standing still (m, at BearSkin.BUILT_SCALE):
## which bones pull a point, which way the fur is combed there, how long it is
## and what colour. For build_bear_looks.gd. Dev tool.

const NOSE: Vector3 = Vector3(0.0, 1.66, 0.58)
const CREAM: Color = Color(0.945, 0.915, 0.85)
const WHITE: Color = Color(0.975, 0.965, 0.935)
const YELLOW: Color = Color(0.885, 0.815, 0.68)

var _noise: FastNoiseLite = FastNoiseLite.new()


func _init() -> void:
	_noise.seed = 7
	_noise.frequency = 3.5


## The bones that pull a point of the body, the clothes or the legs, with
## their shares: {bone: 0..1}. The arms' shares come from the first tool.
func pulls(p: Vector3) -> Dictionary[int, float]:
	var out: Dictionary[int, float] = {}
	var head: float = smoothstep(1.3, 1.52, p.y + p.z * 0.25)
	var chest: float = smoothstep(0.62, 1.0, p.y) * (1.0 - head)
	var s: int = 0 if p.x < 0.0 else 1
	var ear: float = smoothstep(1.735, 1.775, p.y) * smoothstep(0.145, 0.17, absf(p.x))
	out[BearSkin.HEAD] = head * (1.0 - ear)
	out[BearSkin.EARS[s]] = head * ear
	out[BearSkin.CHEST] = chest
	var left: float = 1.0 - head - chest
	var leg: float = 1.0 - smoothstep(0.36, 0.6, p.y)
	var right: float = smoothstep(-0.09, 0.09, p.x)
	var shin: float = 1.0 - smoothstep(0.19, 0.36, p.y)
	var paw: float = 1.0 - smoothstep(0.08, 0.17, p.y)
	out[BearSkin.BODY] = left * (1.0 - leg)
	for i: int in 2:
		var share: float = left * leg * (right if i == 1 else 1.0 - right)
		out[BearSkin.THIGHS[i]] = share * (1.0 - shin)
		out[BearSkin.SHINS[i]] = share * shin * (1.0 - paw)
		out[BearSkin.PAWS[i]] = share * shin * paw
	return out


## The same for clothes: over the legs they hang on the HEMS bones, and on top of the shoulder they go along with the arm, as
## the skin does.
func hangs(p: Vector3) -> Dictionary[int, float]:
	var out: Dictionary[int, float] = pulls(p)
	for i: int in 2:
		out[BearSkin.HEMS[i]] = out[BearSkin.THIGHS[i]] + out[BearSkin.SHINS[i]] + out[BearSkin.PAWS[i]]
		for bone: int in [BearSkin.THIGHS[i], BearSkin.SHINS[i], BearSkin.PAWS[i]]:
			out.erase(bone)
	var arm: float = smoothstep(1.2, 1.36, p.y) * smoothstep(0.24, 0.5, absf(p.x))
	for bone: int in out:
		out[bone] *= 1.0 - arm
	out[BearSkin.UPPER[0 if p.x < 0.0 else 1]] = arm
	return out


## The four biggest of `shares` as [bones, weights] that add up to 1.
static func four(shares: Dictionary[int, float]) -> Array:
	var order: Array = shares.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return shares[a] > shares[b])
	var bones: PackedInt32Array = [0, 0, 0, 0]
	var weights: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0]
	var total: float = 0.0
	for i: int in mini(4, order.size()):
		bones[i] = order[i]
		weights[i] = shares[order[i]]
		total += weights[i]
	for i: int in 4:
		weights[i] /= total
	return [bones, weights]


## Which way the fur lies at `p` on a skin that faces `normal`; `on_arm`: how
## much of the point belongs to an arm.
func comb(p: Vector3, normal: Vector3, on_arm: float) -> Vector3:
	var flow: Vector3 = Vector3(p.x * 0.25, -1.0, -0.25)
	var s: int = 0 if p.x < 0.0 else 1
	if on_arm > 0.0:
		var elbow: Vector3 = BearSkin.joint(BearSkin.ELBOW, s)
		var down: Vector3 = elbow - BearSkin.joint(BearSkin.SHOULDER, s)
		var out: Vector3 = BearSkin.joint(BearSkin.HAND, s) - elbow
		var lower: float = smoothstep(-0.08, 0.1, (p - elbow).dot((out.normalized() - down.normalized() * -1.0).normalized()))
		flow = flow.lerp(down.normalized().lerp(out.normalized(), lower), on_arm)
	var face: float = smoothstep(1.42, 1.6, p.y + p.z * 0.3)
	flow = flow.lerp((p - NOSE - Vector3(0.0, 0.04, 0.03)).normalized() + Vector3(0.0, -0.15, 0.0), face)
	var flat: Vector3 = flow.slide(normal)
	return flat.normalized() if flat.length() > 0.02 else normal.cross(Vector3.RIGHT).normalized()


## How long the fur is at `p` (0 none .. 1), before the clothes cover it.
func fur(p: Vector3, normal: Vector3) -> float:
	var out: float = 0.85 + 0.25 * smoothstep(0.9, 0.55, p.y)
	var from_nose: float = p.distance_to(NOSE)
	var face: float = smoothstep(1.4, 1.52, p.y + p.z * 0.3)
	var short: float = lerpf(0.1, 0.85, smoothstep(0.08, 0.42, from_nose))
	out = lerpf(out, short, face)
	var side: Vector3 = Vector3(absf(p.x), p.y, p.z)
	out *= smoothstep(0.024, 0.085, side.distance_to(BearSkin.EYE)) * 0.8 + 0.2 if side.distance_to(BearSkin.EYE) > 0.029 else 0.0
	var ear: float = smoothstep(1.73, 1.78, p.y) * smoothstep(0.14, 0.17, absf(p.x))
	out = lerpf(out, 0.32, ear)
	out *= lerpf(0.3, 1.0, smoothstep(0.03, 0.2, p.y))  # short on the feet, none under them
	if p.y < 0.03 and normal.y < -0.3:
		out = 0.0
	var hand: float = side.distance_to(BearSkin.HAND + Vector3(0.0, 0.0, 0.03))
	out *= lerpf(0.35, 1.0, smoothstep(0.05, 0.22, hand))
	return clampf(out, 0.0, 1.0)


## The colour of the fur at `p`: whiter on the back and the head, yellower
## low down and underneath, never quite even.
func tone(p: Vector3, normal: Vector3) -> Color:
	var low: float = smoothstep(0.75, 0.1, p.y) * 0.55 + smoothstep(0.1, -0.8, normal.y) * 0.3
	var high: float = smoothstep(1.0, 1.7, p.y) * 0.7 + smoothstep(0.0, 1.0, normal.y) * 0.3
	var out: Color = CREAM.lerp(WHITE, clampf(high, 0.0, 1.0)).lerp(YELLOW, clampf(low, 0.0, 0.8))
	var patch: float = _noise.get_noise_3dv(p * 1.6) * 0.5 + _noise.get_noise_3dv(p * 5.0) * 0.25
	out = out.lerp(YELLOW, clampf(patch, 0.0, 1.0) * 0.55)
	var inside_ear: float = smoothstep(1.73, 1.78, p.y) * smoothstep(0.14, 0.17, absf(p.x)) * smoothstep(0.3, 0.8, normal.z)
	out = out.lerp(Color(0.62, 0.5, 0.42), inside_ear * 0.6)
	var eye: float = Vector3(absf(p.x), p.y, p.z).distance_to(BearSkin.EYE)
	return out.lerp(Color(0.13, 0.1, 0.09), smoothstep(0.035, 0.027, eye))  # dark skin round the eyes
