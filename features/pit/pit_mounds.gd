class_name PitMounds
## Raised mounds of ice on top of the pit (Avery: "the pit isn't exactly
## flat"). Each mound holds one small, easy find so new players learn careful
## extraction before digging down. A mound is a squashed ball (an ellipsoid
## inside its AABB) blended smoothly into the flat surface.
## Placed from the pit's seed, so every PC gets the same mounds.
## Pure math. Must NOT create nodes or change ice.

## How softly (m) a mound blends into the flat ice around it.
const BLEND: float = 0.35
## Separate random stream from the finds (changing mounds keeps find spots).
const SEED_SALT: int = 0x6d6f756e


## Mound shapes (pit space) for this seed: AABBs whose inscribed ellipsoid is
## the mound. The lower half is buried, so the visible bump is the top half.
static func place(config: PitConfig, seed: int) -> Array[AABB]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed ^ SEED_SALT
	var surface: float = config.depth()
	var mounds: Array[AABB] = []
	var camp: Rect2 = config.camp_rect().grow(config.mound_camp_gap)
	for i: int in config.mound_count:
		for attempt: int in config.placement_tries:
			var angle: float = rng.randf() * TAU
			var dist: float = rng.randf_range(config.mound_distance.x, config.mound_distance.y)
			var center: Vector2 = config.camp_center + Vector2.from_angle(angle) * dist
			var r: Vector2 = Vector2(rng.randf_range(config.mound_radius.x, config.mound_radius.y),
					rng.randf_range(config.mound_radius.x, config.mound_radius.y))
			var h: float = rng.randf_range(config.mound_height.x, config.mound_height.y)
			var foot: Rect2 = Rect2(center - r, r * 2.0)
			if not Rect2(Vector2.ONE * 1.5, config.size_xz - Vector2.ONE * 3.0).encloses(foot) or foot.intersects(camp):
				continue
			var box: AABB = AABB(Vector3(foot.position.x, surface - h, foot.position.y), Vector3(foot.size.x, h * 2.0, foot.size.y))
			var free: bool = true
			for other: AABB in mounds:
				if box.grow(config.find_gap).intersects(other):
					free = false
					break
			if free:
				mounds.append(box)
				break
	return mounds


## Where the find inside a mound goes: centred, a little above the flat surface.
static func find_box(mound: AABB, surface_y: float, size: Vector3) -> AABB:
	var c: Vector3 = mound.get_center()
	return AABB(Vector3(c.x - size.x * 0.5, surface_y + 0.35 - size.y * 0.5, c.z - size.z * 0.5), size)


## Signed distance (approximate) to one mound's ellipsoid. Negative = inside.
static func ellipsoid(p: Vector3, mound: AABB) -> float:
	var r: Vector3 = mound.size * 0.5
	var q: Vector3 = p - mound.get_center()
	var k0: float = (q / r).length()
	var k1: float = (q / (r * r)).length()
	return k0 * (k0 - 1.0) / k1 if k1 > 0.0 else -minf(r.x, minf(r.y, r.z))


## Distance to the untouched ice surface: the flat top with the mounds blended in.
static func surface_distance(p: Vector3, surface_y: float, mounds: Array[AABB]) -> float:
	var d: float = p.y - surface_y
	for mound: AABB in mounds:
		d = _smooth_min(d, ellipsoid(p, mound), BLEND)
	return d


## Distance to one mound blended into the flat surface (stamped into the ice).
static func mound_distance(p: Vector3, surface_y: float, mound: AABB) -> float:
	return _smooth_min(p.y - surface_y, ellipsoid(p, mound), BLEND)


static func _smooth_min(a: float, b: float, k: float) -> float:
	var h: float = clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)
