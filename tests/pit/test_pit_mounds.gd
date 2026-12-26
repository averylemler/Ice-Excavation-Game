extends TestCase
## Mound shape (PitMounds): natural bumps that stay in their box and keep
## their find buried.

const CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")


func test_mounds_cover_their_find_and_stay_in_their_box() -> void:
	for seed: int in [1, 42, 4242, 99999, 123456]:
		var layout: Array[Dictionary] = PitLayout.place(CONFIG, seed)
		var mounds: Array[AABB] = PitMounds.place(CONFIG, seed)
		var surface: float = CONFIG.depth()
		check_eq(mounds.size(), CONFIG.mound_count, "seed %d: every mound placed" % seed)
		for mound: AABB in mounds:
			var peak: float = 0.0
			for i: int in 41:
				for j: int in 41:
					var x: float = lerpf(mound.position.x - 0.3, mound.end.x + 0.3, float(i) / 40.0)
					var z: float = lerpf(mound.position.z - 0.3, mound.end.z + 0.3, float(j) / 40.0)
					var h: float = PitMounds.height_at(x, z, mound)
					peak = maxf(peak, h)
					if x < mound.position.x or x > mound.end.x or z < mound.position.z or z > mound.end.z:
						check(h == 0.0, "seed %d: flat outside the mound's box" % seed)
			check(peak <= mound.size.y * 0.5 + 0.001, "seed %d: no higher than its box" % seed)
		for entry: Dictionary in layout:
			var index: int = entry["mound"]
			if index < 0:
				continue
			var box: AABB = entry["box"]
			for corner: Vector3 in [box.end, Vector3(box.position.x, box.end.y, box.end.z),
					Vector3(box.end.x, box.end.y, box.position.z), Vector3(box.position.x, box.end.y, box.position.z)]:
				check(PitMounds.surface_distance(corner, surface, mounds) < 0.0,
						"seed %d: mound find's top corner is under ice" % seed)


func test_outline_is_not_a_plain_ellipse() -> void:
	var mound: AABB = PitMounds.place(CONFIG, 4242)[0]
	var c: Vector3 = mound.get_center()
	var edges: Array[float] = []
	for k: int in 8:  # walk out from the centre in 8 directions until the ice ends
		var dir: Vector2 = Vector2.from_angle(TAU * float(k) / 8.0)
		var r: float = 0.0
		while PitMounds.height_at(c.x + dir.x * r * mound.size.x * 0.5, c.z + dir.y * r * mound.size.z * 0.5, mound) > 0.0:
			r += 0.01
		edges.append(r)
	var lo: float = edges.min()
	var hi: float = edges.max()
	check(hi - lo > 0.1, "edge wobbles (%.2f to %.2f of the box)" % [lo, hi])


func test_sign_stands_at_the_mound_nearest_camp() -> void:
	var mounds: Array[AABB] = PitMounds.place(CONFIG, 4242)
	var index: int = PitMounds.nearest(mounds, CONFIG.camp_center)
	var spot: Vector2 = PitMounds.sign_spot(mounds[index], CONFIG.camp_center)
	var c: Vector3 = mounds[index].get_center()
	check(spot.distance_to(CONFIG.camp_center) < Vector2(c.x, c.z).distance_to(CONFIG.camp_center), "sign on the camp side")
	check_eq(PitMounds.height_at(spot.x, spot.y, mounds[index]), 0.0, "sign stands on flat ice, not on the mound")
	check(not CONFIG.camp_rect().has_point(spot), "sign is off the camp deck")


func test_layer_finds_keep_clear_of_mounds() -> void:
	# Avery saw a pine cone and a mitten just beside mounds: layer finds near a
	# mound looked like the mound's own find off to one side.
	for seed: int in [1, 42, 4242, 99999, 123456]:
		var layout: Array[Dictionary] = PitLayout.place(CONFIG, seed)
		var mounds: Array[AABB] = PitMounds.place(CONFIG, seed)
		for entry: Dictionary in layout:
			var box: AABB = entry["box"]
			var index: int = entry["mound"]
			if index >= 0:
				var c: Vector3 = mounds[index].get_center()
				check(Vector2(box.get_center().x, box.get_center().z).distance_to(Vector2(c.x, c.z)) < 0.01,
						"seed %d: mound find is in the middle of its mound" % seed)
				continue
			var foot: Rect2 = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			for mound: AABB in mounds:
				var mound_foot: Rect2 = Rect2(mound.position.x, mound.position.z, mound.size.x, mound.size.z)
				check(not foot.intersects(mound_foot.grow(CONFIG.mound_clearance - 0.01)),
						"seed %d: %s keeps clear of the mounds" % [seed, (entry["definition"] as SpecimenDefinition).id])
	# (The mound kinds are in the top layer's pool again since 2026-12-08: the
	# clearance above keeps a layer copy from looking like a mound's find.)


func test_the_remembered_shape_is_the_same_shape() -> void:
	var mound: AABB = PitMounds.place(CONFIG, 42)[0]
	var quick: Callable = PitMounds.distance_to(CONFIG.depth(), mound)
	var box: AABB = mound.grow(0.3)
	for i: int in 12 * 12 * 12:
		var p: Vector3 = box.position + box.size * Vector3(i % 12, (i / 12) % 12, i / 144) / 11.0
		if quick.call(p) != PitMounds.mound_distance(p, CONFIG.depth(), mound):
			check(false, "different at %s" % p)
			return
