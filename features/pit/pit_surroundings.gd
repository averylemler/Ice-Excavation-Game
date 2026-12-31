class_name PitSurroundings
extends Node3D
## The solid things around and in the pit that can't be dug: snowy ground
## around the round hole, the rock wall along its rim (PitOutline; it leans
## out as the pit widens going down), and the camp deck on its posts (the
## island you can dig around and under). Under the ice is the chamber
## (PitChamber), which builds its own ceiling, wall and floor. Built from PitConfig in
## pit space (same transform as PitTerrain). Placeholder shapes, layer WORLD.
## Must NOT change ice or game state.

const WALL_THICKNESS: float = 2.0
const GROUND_REACH: float = 120.0
const DECK_THICKNESS: float = 0.25
## Points around the rim for the ground and wall meshes.
const RIM_SEGMENTS: int = 180
## The ground reaches this far over the ice's edge, and sits this high above
## the ice surface, so no crack shows between them.
const GROUND_OVERLAP: float = 0.03
const GROUND_LIFT: float = 0.01

@export var config: PitConfig
@export var snow_material: Material
@export var rock_material: Material
@export var wood_material: Material


## (Re)builds every piece from the config.
func build() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var depth: float = config.depth()
	# Snow ground around the round hole, and the rock wall along the rim down
	# to the chamber's ceiling.
	_rim_ground(depth + GROUND_LIFT)
	_rim_wall(ceiling_y(config), depth + GROUND_LIFT)
	# Camp deck and its posts.
	var deck: Rect2 = config.camp_rect()
	_box("CampDeck", Vector3(deck.position.x, depth + config.deck_height - DECK_THICKNESS, deck.position.y),
		Vector3(deck.size.x, DECK_THICKNESS, deck.size.y), wood_material)
	var i: int = 0
	for post: Vector2 in config.post_positions():
		var base: float = ceiling_y(config)
		_post("Post%d" % i, Vector3(post.x, base, post.y), depth + config.deck_height - DECK_THICKNESS - base)
		i += 1


## Pit-space height of the chamber's rock ceiling: just under the ice's underside.
static func ceiling_y(pit: PitConfig) -> float:
	return pit.floor_y() - pit.cell_size * 0.5


# A flat ring of snow from just inside the rim out to GROUND_REACH.
func _rim_ground(y: float) -> void:
	var c: Vector2 = PitOutline.centre(config)
	var faces: PackedVector3Array = PackedVector3Array()
	for i: int in RIM_SEGMENTS:
		var a0: float = TAU * i / RIM_SEGMENTS
		var a1: float = TAU * (i + 1) / RIM_SEGMENTS
		var i0: Vector3 = _rim_point(c, a0, PitOutline.radius_at(config, a0) - GROUND_OVERLAP, y)
		var i1: Vector3 = _rim_point(c, a1, PitOutline.radius_at(config, a1) - GROUND_OVERLAP, y)
		var o0: Vector3 = _rim_point(c, a0, GROUND_REACH, y)
		var o1: Vector3 = _rim_point(c, a1, GROUND_REACH, y)
		faces.append_array(PackedVector3Array([i0, o0, o1, i0, o1, i1]))  # clockwise from above
	_faces_body("Ground", faces, snow_material)


# The rock wall: the rim pushed down to the chamber's ceiling, leaning out as
# the pit widens (PitConfig.rim_scale), facing in.
func _rim_wall(bottom: float, top: float) -> void:
	var c: Vector2 = PitOutline.centre(config)
	var faces: PackedVector3Array = PackedVector3Array()
	var s_top: float = config.rim_scale(top)
	var s_bottom: float = config.rim_scale(bottom)
	for i: int in RIM_SEGMENTS:
		var a0: float = TAU * i / RIM_SEGMENTS
		var a1: float = TAU * (i + 1) / RIM_SEGMENTS
		var r0: float = PitOutline.radius_at(config, a0)
		var r1: float = PitOutline.radius_at(config, a1)
		var b0: Vector3 = _rim_point(c, a0, r0 * s_bottom, bottom)
		var b1: Vector3 = _rim_point(c, a1, r1 * s_bottom, bottom)
		var t0: Vector3 = _rim_point(c, a0, r0 * s_top, top)
		var t1: Vector3 = _rim_point(c, a1, r1 * s_top, top)
		faces.append_array(PackedVector3Array([t0, t1, b1, t0, b1, b0]))  # clockwise from inside
	_faces_body("RimWall", faces, rock_material)


func _rim_point(c: Vector2, angle: float, radius: float, y: float) -> Vector3:
	return Vector3(c.x + cos(angle) * radius, y, c.y + sin(angle) * radius)


func _faces_body(node_name: String, faces: PackedVector3Array, material: Material) -> void:
	add_child(faces_body(node_name, faces, material, true))


## A static rock/snow body from triangle `faces` (pit space): a mesh with
## world-aligned UVs and a matching concave collision on the WORLD layer.
## Also used by PitChamber for the chamber's cave walls.
static func faces_body(node_name: String, faces: PackedVector3Array, material: Material,
		cast_shadows: bool) -> StaticBody3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in faces:
		st.set_uv(Vector2(v.x, v.z) * 0.25 + Vector2(0.0, v.y * 0.25))
		st.add_vertex(v)
	st.generate_normals()
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = st.commit()
	view.material_override = material
	if not cast_shadows:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	body.add_child(view)
	body.add_child(col)
	return body


func _box(node_name: String, corner: Vector3, box_size: Vector3, material: Material) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	body.position = corner + box_size * 0.5
	body.set_meta(&"step_sound", &"step_wood")  # Footsteps
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	body.add_child(view)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box_size
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)


func _post(node_name: String, base: Vector3, height: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	body.position = base + Vector3.UP * height * 0.5
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = config.post_radius
	mesh.bottom_radius = config.post_radius
	mesh.height = height
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = wood_material
	body.add_child(view)
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = config.post_radius
	shape.height = height
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
