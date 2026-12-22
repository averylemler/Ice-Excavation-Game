class_name SupportBeam
extends Interactable
## One standing support beam (placeholder shapes): a timber post from the
## floor to the ice roof with a plank on top and a foot at the bottom.
## E takes it down (CaveInView passes that to CaveInService).

const WOOD: Color = Color(0.55, 0.38, 0.2)
const POST: float = 0.16
const PLANK: Vector3 = Vector3(1.2, 0.12, 0.3)


## Builds the beam `height` m tall. Call once after adding to the tree.
func build(height: float) -> void:
	prompt = "Press E to take down the support beam"
	add_model(self, height)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.3, height, 0.3)
	shape.shape = box
	shape.position.y = height * 0.5
	add_child(shape)


## Adds a beam's look, `height` m tall, to `parent` (also its blueprint).
static func add_model(parent: Node3D, height: float) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.9)
	ShapeKit.box(parent, Vector3(POST, height, POST), wood, Vector3(0.0, height * 0.5, 0.0))
	ShapeKit.box(parent, PLANK, wood, Vector3(0.0, height - PLANK.y * 0.5, 0.0))
	ShapeKit.box(parent, Vector3(0.5, 0.1, 0.5), ShapeKit.mat(WOOD.darkened(0.3), 0.9), Vector3(0.0, 0.05, 0.0))
