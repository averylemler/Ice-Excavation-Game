class_name Specimen
extends Node3D
## The frozen creature in the world (root of its model scene). Knows its own
## shape, where its exposure sample points are, and which ones are uncovered.
## Must be a direct child of the IceTerrain (PitTerrain) so both
## share the same local space.
## Must NOT change condition, money or ice (SpecimenService does that).

## Seed for placing sample points, so every PC gets the same points.
const SAMPLE_SEED: int = 7331
## Cavity is shrunk by this much so its surface hides inside the opaque model.
const CAVITY_INSET: float = 0.02

var shape: SpecimenShape = SpecimenShape.new()
var definition: SpecimenDefinition = null

var _points: PackedVector3Array = PackedVector3Array()  # specimen-local
var _normals: PackedVector3Array = PackedVector3Array()
var _exposed: PackedByteArray = PackedByteArray()
var _exposed_count: int = 0
var _debug_points: MeshInstance3D = null
var _bounds: AABB = AABB()


## Builds the shape, collision and sample points. Call once after adding to the tree.
func setup(p_definition: SpecimenDefinition) -> void:
	definition = p_definition
	shape.build_from(self)
	_points = shape.sample_surface(definition.sample_point_count, SAMPLE_SEED, 0.004)
	_normals.resize(_points.size())
	for i: int in _points.size():
		_normals[i] = shape.normal_at(_points[i])
	_exposed.resize(_points.size())
	_exposed.fill(0)
	_exposed_count = 0
	_bounds = AABB()
	var probes: PackedVector3Array = probe_positions_block()
	if not probes.is_empty():
		_bounds = AABB(probes[0], Vector3.ZERO)
		for p: Vector3 in probes:
			_bounds = _bounds.expand(p)
	_build_collision()
	SpecimenSurface.apply(self)  # cosmetic only


## Takes the find out of the world once it is freed (it flies to the find
## board at camp): hidden, and nothing bumps into it any more.
func take_out_of_ice() -> void:
	visible = false
	var body: StaticBody3D = get_node_or_null("SpecimenBody") as StaticBody3D
	if body != null:
		body.collision_layer = 0


## The specimen's space, slightly shrunk, as one entry per primitive part:
## {"center": Vector3 (block space), "reach": float, "distance": Callable(Vector3) -> float}.
## Passed part by part to IceTerrain.subtract_shape() to hollow it out of the ice.
## (Per part keeps each search box small, which matters for the mammoth.)
func cavity_parts() -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for i: int in shape.part_count():
		var b: Vector4 = shape.part_bounds(i)
		parts.append({
			"center": transform * Vector3(b.x, b.y, b.z),
			"reach": b.w + 0.05,
			"distance": _part_cavity_distance.bind(i),
		})
	return parts


func _part_cavity_distance(p_block: Vector3, part: int) -> float:
	return shape.part_distance(transform.affine_inverse() * p_block, part) + CAVITY_INSET


## Box around every exposure probe, in the ice's local space. A carve whose
## area misses this box cannot change this find (cheap test with many finds).
func bounds() -> AABB:
	return _bounds


## Re-checks sample points whose probe lies inside `area` (ice local space).
## Returns true if exposure changed. Pass null to re-check everything.
func update_exposure(volume: IceTerrain, area: Variant) -> bool:
	var box: AABB = area if area is AABB else AABB()
	var check_all: bool = not area is AABB
	var changed: bool = false
	var probe: float = definition.exposure_probe_distance
	for i: int in _points.size():
		var p_block: Vector3 = transform * (_points[i] + _normals[i] * probe)
		if not check_all and not box.has_point(p_block):
			continue
		var now: int = 1 if volume.sample(p_block) > 0.0 else 0
		if now != _exposed[i]:
			_exposed[i] = now
			_exposed_count += 1 if now == 1 else -1
			changed = true
	if changed and _debug_points != null and _debug_points.visible:
		_rebuild_debug_points()
	return changed


## Points just outside the surface, in block space (where the exposure probe
## looks). Used by the specimen_reveal cheat to carve the specimen free.
func probe_positions_block() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in _points.size():
		out.append(transform * (_points[i] + _normals[i] * definition.exposure_probe_distance))
	return out


## Fraction of the specimen that is uncovered, 0..1.
func get_exposure() -> float:
	return float(_exposed_count) / maxf(1.0, float(_points.size()))


## How hard a carve struck the specimen, 0 (safe) .. 1 (chip centre inside it).
## Only the core of the chip (op.damage_radius around its centre, or around
## a beam's whole centre line) counts, so the outer part of a chip can clear
## ice right next to the specimen safely.
func penetration(op: CarveOp) -> float:
	if op.damage_radius <= 0.0:
		return 0.0
	var to_local: Transform3D = transform.affine_inverse()
	var deepest: float = 0.0
	# Points along a beam at most damage_radius apart, but never closer than 3 cm.
	for p: Vector3 in op.axis_points(maxf(op.damage_radius, 0.03)):
		var d: float = shape.distance(to_local * p)
		deepest = maxf(deepest, clampf((op.damage_radius - d) / op.damage_radius, 0.0, 1.0))
	return deepest


## Shows/hides sample points (red = buried, green = exposed). Debug only.
func set_debug_points_visible(on: bool) -> void:
	if _debug_points == null:
		_debug_points = MeshInstance3D.new()
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.no_depth_test = true
		mat.use_point_size = true
		mat.point_size = 6.0
		_debug_points.material_override = mat
		add_child(_debug_points)
	_debug_points.visible = on
	if on:
		_rebuild_debug_points()


func _rebuild_debug_points() -> void:
	var mesh: ImmediateMesh = ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_POINTS)
	for i: int in _points.size():
		mesh.surface_set_color(Color.GREEN if _exposed[i] == 1 else Color.RED)
		mesh.surface_add_vertex(_points[i])
	mesh.surface_end()
	_debug_points.mesh = mesh


func _build_collision() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "SpecimenBody"
	body.collision_layer = PhysicsLayers.SPECIMEN
	body.collision_mask = 0
	add_child(body)
	for mi: MeshInstance3D in SpecimenShape.shape_meshes(self):
		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = _simple_shape(mi.mesh)
		col.transform = SpecimenShape._relative_transform(self, mi)
		body.add_child(col)


## A cheap collision shape for one model part: the matching primitive shape
## when there is one. Convex hulls of smooth meshes had 200 to 2000 points and
## made touching a find slow (BUGS B-006). Other meshes get a simplified hull.
static func _simple_shape(mesh: Mesh) -> Shape3D:
	if mesh is SphereMesh:
		var sphere: SphereShape3D = SphereShape3D.new()
		sphere.radius = (mesh as SphereMesh).radius
		return sphere
	if mesh is CapsuleMesh:
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = (mesh as CapsuleMesh).radius
		capsule.height = maxf((mesh as CapsuleMesh).height, capsule.radius * 2.0)
		return capsule
	if mesh is BoxMesh:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = (mesh as BoxMesh).size
		return box
	if mesh is CylinderMesh:
		var cyl: CylinderMesh = mesh as CylinderMesh
		var hull: PackedVector3Array = PackedVector3Array()
		for i: int in 8:  # an 8-sided prism/cone is plenty for collision
			var a: float = TAU * i / 8.0
			var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
			hull.append(dir * maxf(cyl.top_radius, 0.001) + Vector3.UP * cyl.height * 0.5)
			hull.append(dir * maxf(cyl.bottom_radius, 0.001) - Vector3.UP * cyl.height * 0.5)
		var convex: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		convex.points = hull
		return convex
	return mesh.create_convex_shape(true, true)
