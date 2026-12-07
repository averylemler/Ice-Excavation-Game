class_name PitSurroundings
extends Node3D
## The solid things around and in the pit that can't be dug: snowy ground
## around the hole, rock walls, the bedrock floor, and the camp deck on its
## posts (the island you can dig around and under). Built from PitConfig in
## pit space (same transform as PitTerrain). Placeholder shapes, layer WORLD.
## Must NOT change ice or game state.

const WALL_THICKNESS: float = 2.0
const GROUND_REACH: float = 120.0
const DECK_THICKNESS: float = 0.25

@export var config: PitConfig
@export var snow_material: Material
@export var rock_material: Material
@export var wood_material: Material


## (Re)builds every piece from the config.
func build() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var size: Vector2 = config.size_xz
	var depth: float = config.depth()
	var skin: float = config.cell_size * 0.5  # rock face sits just behind the last ice point
	# Snow ground around the hole (top at the ice surface).
	var g: float = GROUND_REACH
	_box("GroundNorth", Vector3(-g, depth - 1.0, -g), Vector3(size.x + 2.0 * g, 1.0, g), snow_material)
	_box("GroundSouth", Vector3(-g, depth - 1.0, size.y), Vector3(size.x + 2.0 * g, 1.0, g), snow_material)
	_box("GroundWest", Vector3(-g, depth - 1.0, 0.0), Vector3(g, 1.0, size.y), snow_material)
	_box("GroundEast", Vector3(size.x, depth - 1.0, 0.0), Vector3(g, 1.0, size.y), snow_material)
	# Rock walls and bedrock.
	var t: float = WALL_THICKNESS
	_box("WallNorth", Vector3(-t, -t, -t + skin), Vector3(size.x + 2.0 * t, depth + t - 1.0, t), rock_material)
	_box("WallSouth", Vector3(-t, -t, size.y - skin), Vector3(size.x + 2.0 * t, depth + t - 1.0, t), rock_material)
	_box("WallWest", Vector3(-t + skin, -t, 0.0), Vector3(t, depth + t - 1.0, size.y), rock_material)
	_box("WallEast", Vector3(size.x - skin, -t, 0.0), Vector3(t, depth + t - 1.0, size.y), rock_material)
	_box("Bedrock", Vector3(0.0, -t + skin, 0.0), Vector3(size.x, t, size.y), rock_material)
	# Camp deck and its posts.
	var deck: Rect2 = config.camp_rect()
	_box("CampDeck", Vector3(deck.position.x, depth + config.deck_height - DECK_THICKNESS, deck.position.y),
		Vector3(deck.size.x, DECK_THICKNESS, deck.size.y), wood_material)
	var i: int = 0
	for post: Vector2 in config.post_positions():
		_post("Post%d" % i, Vector3(post.x, 0.0, post.y), depth + config.deck_height - DECK_THICKNESS)
		i += 1


func _box(node_name: String, corner: Vector3, box_size: Vector3, material: Material) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	body.position = corner + box_size * 0.5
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
