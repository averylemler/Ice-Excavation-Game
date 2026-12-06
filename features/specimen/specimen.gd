class_name Specimen
extends Node3D
## The frozen creature in the world (root of its model scene). Knows its own
## shape, where its exposure sample points are, and which ones are uncovered.
## Must be a direct child of the IceBlock so both share the same local space.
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
	_build_collision()


## Signed distance in the ICE BLOCK's local space, slightly shrunk. Passed to
## IceBlock.subtract_shape() to hollow out the specimen's space in the ice.
func cavity_distance(p_block: Vector3) -> float:
	return shape.distance(transform.affine_inverse() * p_block) + CAVITY_INSET


## Centre and reach of the cavity in block space (for subtract_shape).
func cavity_bounds() -> Vector4:
	var c: Vector3 = transform.origin
	return Vector4(c.x, c.y, c.z, shape.bounding_radius() * transform.basis.get_scale().x + 0.05)


## Re-checks sample points whose probe lies inside `area` (block space).
## Returns true if exposure changed. Pass null to re-check everything.
func update_exposure(volume: IceVolume, area: Variant) -> bool:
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
## Only the core of the chip (op.damage_radius around its centre) counts, so
## the outer part of a chip can clear ice right next to the specimen safely.
func penetration(op: CarveOp) -> float:
	if op.damage_radius <= 0.0:
		return 0.0
	var d: float = shape.distance(transform.affine_inverse() * op.center)
	return clampf((op.damage_radius - d) / op.damage_radius, 0.0, 1.0)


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
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = mi.mesh.create_convex_shape()
		col.transform = SpecimenShape._relative_transform(self, mi)
		body.add_child(col)
