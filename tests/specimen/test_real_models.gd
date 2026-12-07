extends TestCase
## The Tripo-generated finds (bone, fish, fox): gameplay reads only their hidden
## sphere stand-ins, never the detailed visible mesh (BUGS B-006).

const REAL_MODELS: Array[String] = [
	"res://data/specimens/bone.tres",
	"res://data/specimens/frozen_fish.tres",
	"res://data/specimens/arctic_fox.tres",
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
		check(body.get_child_count() <= 48, "%s: at most 48 collision parts" % path)


func test_sample_points_and_fit_in_block() -> void:
	for path: String in REAL_MODELS:
		var s: Specimen = _spawn(path)
		check_eq(s.probe_positions_block().size(), s.definition.sample_point_count, "%s: all sample points placed" % path)
		var half: float = minf(s.definition.block_size.x, minf(s.definition.block_size.y, s.definition.block_size.z)) * 0.45
		check(s.shape.bounding_radius() < half, "%s: shape fits inside its ice block" % path)


func test_visible_model_hugs_the_shape() -> void:
	# Most of the visible surface should sit within 2 cm of the gameplay shape,
	# so what the player sees uncovered matches the exposure %.
	for path: String in REAL_MODELS:
		var s: Specimen = _spawn(path)
		var near: int = 0
		var total: int = 0
		for mi: Node in s.get_node("Model").find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi as MeshInstance3D
			var xf: Transform3D = s.global_transform.affine_inverse() * m.global_transform
			var faces: PackedVector3Array = m.mesh.get_faces()
			for i: int in range(0, faces.size(), 15):
				total += 1
				if absf(s.shape.distance(xf * faces[i])) < 0.02:
					near += 1
		check(total > 0 and float(near) / float(total) > 0.8, "%s: %d of %d surface points near the shape" % [path, near, total])
