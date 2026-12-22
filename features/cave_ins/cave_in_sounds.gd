class_name CaveInSounds
## The sounds of a cave-in, made in code (placeholders until real audio): a
## creak of cracking ice and the long rumble of the roof coming down. Made
## once, then shared. Must NOT know about game state.

const RATE: int = 22050
const CREAK_SECONDS: float = 0.9
const RUMBLE_SECONDS: float = 2.6

static var _creak: AudioStreamWAV = null
static var _rumble: AudioStreamWAV = null


## A groan with a few sharp cracks in it.
static func creak() -> AudioStreamWAV:
	if _creak == null:
		var rng: RandomNumberGenerator = _rng()
		var data: PackedFloat32Array = PackedFloat32Array()
		data.resize(int(RATE * CREAK_SECONDS))
		var phase: float = 0.0
		var snap: float = 0.0
		for i: int in data.size():
			var t: float = float(i) / data.size()
			phase += TAU * (95.0 - 45.0 * t + 12.0 * sin(t * 40.0)) / RATE
			if rng.randf() < 9.0 / RATE:
				snap = 1.0
			snap *= 0.9965
			var groan: float = signf(sin(phase)) * 0.16 * sin(PI * t)
			data[i] = groan + rng.randf_range(-1.0, 1.0) * snap * 0.7 * (1.0 - t)
		_creak = _wav(data)
	return _creak


## Deep rolling noise that swells and dies away.
static func rumble() -> AudioStreamWAV:
	if _rumble == null:
		var rng: RandomNumberGenerator = _rng()
		var data: PackedFloat32Array = PackedFloat32Array()
		data.resize(int(RATE * RUMBLE_SECONDS))
		var low: float = 0.0
		var hit: float = 0.0
		for i: int in data.size():
			var t: float = float(i) / data.size()
			low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.05)
			if rng.randf() < 14.0 / RATE:
				hit = 1.0
			hit *= 0.998
			var swell: float = minf(t * 6.0, 1.0) * pow(1.0 - t, 0.7)
			data[i] = (low * 3.2 + rng.randf_range(-1.0, 1.0) * hit * 0.35) * swell
		_rumble = _wav(data)
	return _rumble


static func _rng() -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	return rng


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
