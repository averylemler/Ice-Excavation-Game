class_name PitMounds
## Raised mounds of ice on top of the pit (Avery: "the pit isn't exactly
## flat"). Each mound holds one small, easy find so new players learn careful
## extraction before digging down. A mound is a snow-drift-like bump: a
## height field with a wobbly outline, a soft foot and gentle ripples on top
## (Avery found plain squashed balls too round). It fits inside its AABB; its
## wobble comes from a hash of the AABB, so the AABB alone describes it.
## Placed from the pit's seed, so every PC gets the same mounds.
## Pure math. Must NOT create nodes or change ice.

## Margin (m) around a mound's AABB that its ice work may touch.
const BLEND: float = 0.35
## The outline wobbles between these fractions of the AABB's half size.
const OUTLINE_MEAN: float = 0.76
## Ripples on top, as a fraction of the mound's height.
const RIPPLE: float = 0.08
## Step (m) for the slope used to turn height into distance.
const SLOPE_STEP: float = 0.05
## Beyond this height difference (m) the slope is skipped, and the distance is
## scaled by FAR_SCALE (below 1 / sqrt(1 + steepest slope^2), so never too big).
const FAR: float = 0.3
const FAR_SCALE: float = 0.4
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
			if not PitOutline.encloses(config, foot, 1.5) or foot.intersects(camp) \
					or _on_walkway(config, center, maxf(r.x, r.y)):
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


## True if a mound (centre, radius) would rise across the museum's boardwalk.
static func _on_walkway(config: PitConfig, center: Vector2, radius: float) -> bool:
	var dir: Vector2 = Vector2.from_angle(deg_to_rad(config.walkway_degrees))
	var rel: Vector2 = center - config.camp_center
	var along: float = rel.dot(dir)
	if along < -radius:
		return false  # behind the camp
	return absf(rel.cross(dir)) < radius + config.walkway_clearance


## Where the find inside a mound goes: centred, a little above the flat surface.
static func find_box(mound: AABB, surface_y: float, size: Vector3) -> AABB:
	var c: Vector3 = mound.get_center()
	return AABB(Vector3(c.x - size.x * 0.5, surface_y + 0.35 - size.y * 0.5, c.z - size.z * 0.5), size)


## Index of the mound nearest to a pit-space x, z point (-1 if none).
static func nearest(mounds: Array[AABB], point: Vector2) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in mounds.size():
		var c: Vector3 = mounds[i].get_center()
		var d: float = Vector2(c.x, c.z).distance_squared_to(point)
		if d < best_d:
			best_d = d
			best = i
	return best


## Where the "Dig here" sign stands (pit-space x, z): at the foot of the
## mound, on the side facing `toward` (the camp).
static func sign_spot(mound: AABB, toward: Vector2) -> Vector2:
	var c: Vector3 = mound.get_center()
	var centre: Vector2 = Vector2(c.x, c.z)
	var dir: Vector2 = (toward - centre).normalized()
	var reach: float = Vector2(mound.size.x * 0.5 * absf(dir.x), mound.size.z * 0.5 * absf(dir.y)).length()
	return centre + dir * (reach * OUTLINE_MEAN + 0.5)


## Height (m) of a mound above the flat surface at pit-space x, z (0 outside).
static func height_at(x: float, z: float, mound: AABB) -> float:
	var half: Vector3 = mound.size * 0.5
	var c: Vector3 = mound.get_center()
	var q: Vector2 = Vector2((x - c.x) / half.x, (z - c.z) / half.z)
	var len: float = q.length()
	if len >= 1.0:
		return 0.0
	var k: Vector3 = _phases(c)
	var angle: float = atan2(q.y, q.x)
	var edge: float = OUTLINE_MEAN + 0.12 * sin(2.0 * angle + k.x) + 0.08 * sin(3.0 * angle + k.y) \
			+ 0.04 * sin(5.0 * angle + k.z)
	var s: float = len / edge
	if s >= 1.0:
		return 0.0
	var t: float = clampf((s - 0.1) / 0.9, 0.0, 1.0)
	var profile: float = 1.0 - t * t * t * (t * (t * 6.0 - 15.0) + 10.0)  # smootherstep: soft top and foot
	var ripple: float = 1.0 + RIPPLE * sin(q.x * 3.1 + k.y) * sin(q.y * 2.7 + k.z)
	return half.y * profile * ripple / (1.0 + RIPPLE)


## Distance to the untouched ice surface: the flat top with the mounds on it.
static func surface_distance(p: Vector3, surface_y: float, mounds: Array[AABB]) -> float:
	for mound: AABB in mounds:
		if p.x > mound.position.x and p.x < mound.end.x and p.z > mound.position.z and p.z < mound.end.z:
			return mound_distance(p, surface_y, mound)
	return p.y - surface_y


## Distance (approximate, negative = inside) to one mound on the flat surface.
static func mound_distance(p: Vector3, surface_y: float, mound: AABB) -> float:
	var h: float = height_at(p.x, p.z, mound)
	if h <= 0.0:
		return p.y - surface_y
	var raw: float = p.y - surface_y - h
	if absf(raw) > FAR:
		return raw * FAR_SCALE  # far from the surface: a safe underestimate, no slope needed
	return raw / _steepness(p.x, p.z, h, mound)


## mound_distance() for one mound as a Callable(Vector3) -> float that
## remembers each column's height and slope: raising a mound asks for every
## point of the same few thousand columns.
static func distance_to(surface_y: float, mound: AABB) -> Callable:
	var heights: Dictionary[Vector2, float] = {}
	var steepness: Dictionary[Vector2, float] = {}
	return func(p: Vector3) -> float:
		var at: Vector2 = Vector2(p.x, p.z)
		if not heights.has(at):
			heights[at] = height_at(p.x, p.z, mound)
		var h: float = heights[at]
		if h <= 0.0:
			return p.y - surface_y
		var raw: float = p.y - surface_y - h
		if absf(raw) > FAR:
			return raw * FAR_SCALE
		if not steepness.has(at):
			steepness[at] = _steepness(p.x, p.z, h, mound)
		return raw / steepness[at]


# How much longer the way straight up out of a mound is than the shortest way.
static func _steepness(x: float, z: float, h: float, mound: AABB) -> float:
	var gx: float = (height_at(x + SLOPE_STEP, z, mound) - h) / SLOPE_STEP
	var gz: float = (height_at(x, z + SLOPE_STEP, mound) - h) / SLOPE_STEP
	return sqrt(1.0 + gx * gx + gz * gz)


# Three wobble phases from the mound's position (cheap, same on every PC).
static func _phases(c: Vector3) -> Vector3:
	return Vector3(fposmod(sin(c.x * 12.9898 + c.z * 78.233) * 43758.5453, TAU),
			fposmod(sin(c.x * 39.3468 + c.z * 11.135) * 24634.6345, TAU),
			fposmod(sin(c.x * 73.156 + c.z * 52.235) * 12345.6789, TAU))
