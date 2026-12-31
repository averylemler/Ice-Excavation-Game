extends TestCase
## The Tripo-generated finds (bone, fish, fox, penguins, skull, UFO and the 12 from round 5): gameplay reads only their hidden
## sphere stand-ins, never the detailed visible mesh (BUGS B-006).

const REAL_MODELS: Array[String] = [
	"res://data/specimens/bone.tres",
	"res://data/specimens/frozen_fish.tres",
	"res://data/specimens/arctic_fox.tres",
	"res://data/specimens/penguin_pair.tres",
	"res://data/specimens/dinosaur_skull.tres",
	"res://data/specimens/ufo.tres",
	"res://data/specimens/pufferfish.tres",
	"res://data/specimens/pocket_watch.tres",
	"res://data/specimens/king_crab.tres",
	"res://data/specimens/viking_helmet.tres",
	"res://data/specimens/angler_fish.tres",
	"res://data/specimens/pixel_miner.tres",
	"res://data/specimens/sea_turtle.tres",
	"res://data/specimens/polar_bear_cub.tres",
	"res://data/specimens/narwhal.tres",
	"res://data/specimens/ice_king.tres",
	"res://data/specimens/frost_dragon.tres",
	"res://data/specimens/steam_tugboat.tres",
	"res://data/specimens/mosswick_tree_statue.tres",
	"res://data/specimens/spinosaurus_skeleton.tres",
	"res://data/specimens/mining_locomotive.tres",
	"res://data/specimens/jade_dragon.tres",
]

var _made: Array[Node] = []


func after_each() -> void:
	for n: Node in _made:
		n.queue_free()
	_made.clear()
	await wait_frames(1)


func _spawn(path: String) -> Specimen:
	var def: SpecimenDefinition = load(path) as SpecimenDefinition
	var s: Specimen = def.scene.instantiate() as Specimen
	tree.root.add_child(s)
	_made.append(s)
	s.setup(def)
	return s


func test_shape_comes_from_hidden_parts_only() -> void:
	for path: String in REAL_MODELS:
		var s: Specimen = _spawn(path)
		var parts: Node3D = s.get_node(SpecimenShape.SHAPE_NODE) as Node3D
		check(not parts.visible, "%s: stand-in parts are hidden" % path)
		check_eq(s.shape.part_count(), parts.get_child_count(), "%s: one shape part per stand-in" % path)


func test_collision_is_cheap_spheres() -> void:
	for path: String in REAL_MODELS:
		var s: Specimen = _spawn(path)
		var body: StaticBody3D = s.get_node("SpecimenBody") as StaticBody3D
		var all_spheres: bool = true
		for c: Node in body.get_children():
			all_spheres = all_spheres and (c as CollisionShape3D).shape is SphereShape3D
		check(all_spheres, "%s: no convex hull of the detailed mesh" % path)
		check(body.get_child_count() <= 128, "%s: at most 128 collision parts" % path)


func test_sample_points_and_fit_in_block() -> void:
	for path: String in REAL_MODELS:
		var s: Specimen = _spawn(path)
		check_eq(s.probe_positions_block().size(), s.definition.sample_point_count, "%s: all sample points placed" % path)
		var box: AABB = s.shape.bounds()
		var block: AABB = AABB(Vector3.ZERO, s.definition.block_size).grow(-s.definition.cell_size * 2.0)
		var at: Vector3 = s.definition.block_size * s.definition.position_in_block
		check(block.encloses(AABB(box.position + at, box.size)), "%s: shape fits inside its ice block" % path)


func test_setup_is_quick() -> void:
	# Building the shape, points and collision happens when a level loads.
	for path: String in REAL_MODELS:
		var t0: int = Time.get_ticks_msec()
		_spawn(path)
		var ms: int = Time.get_ticks_msec() - t0
		print("    %s setup %d ms" % [path.get_file(), ms])
		check(ms < 1500, "%s: setup took %d ms" % [path, ms])


func test_visible_model_hugs_the_shape() -> void:
	# Most of the visible surface should sit within 2 ice cells (at least 2 cm)
	# of the gameplay shape, so what the player sees uncovered matches the
	# exposure %. Finer than the ice grid would not show.
	for path: String in REAL_MODELS:
		var s: Specimen = _spawn(path)
		var tolerance: float = maxf(0.02, s.definition.cell_size * 2.0)
		var near: int = 0
		var total: int = 0
		for mi: Node in s.get_node("Model").find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi as MeshInstance3D
			var xf: Transform3D = s.global_transform.affine_inverse() * m.global_transform
			var faces: PackedVector3Array = m.mesh.get_faces()
			for i: int in range(0, faces.size(), 15):
				total += 1
				if absf(s.shape.distance(xf * faces[i])) < tolerance:
					near += 1
		check(total > 0 and float(near) / float(total) > 0.8, "%s: %d of %d surface points near the shape" % [path, near, total])
