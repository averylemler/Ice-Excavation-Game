class_name SleepingBag
extends Interactable
## The sleeping bag inside the camp tent (placeholder shapes: a padded bag,
## its rolled-back top and a pillow). E on it asks to sleep (the level's
## SleepView passes that to SleepService). Also the tent's warm spot: the
## ColdMeter counts a player near it as sheltered from the night.

## Builds the bag from `config`. Call once after adding to the tree.
func build(config: SurvivalConfig) -> void:
	name = "SleepingBag"
	prompt = "Press E to sleep"
	var size: Vector3 = config.bag_size
	var cloth: StandardMaterial3D = ShapeKit.mat(config.bag_color, 0.95)
	var lining: StandardMaterial3D = ShapeKit.mat(config.bag_color.lightened(0.35), 0.95)
	ShapeKit.box(self, Vector3(size.x, size.y, size.z), cloth, Vector3(0.0, size.y * 0.5, 0.0))
	# The top folded back at the head end shows the lining.
	ShapeKit.box(self, Vector3(size.x * 0.28, size.y * 0.6, size.z * 1.02), lining,
			Vector3(-size.x * 0.22, size.y + size.y * 0.15, 0.0))
	ShapeKit.sphere(self, Vector3(size.x * 0.2, size.y * 1.1, size.z * 0.8), ShapeKit.mat(config.pillow_color, 0.9),
			Vector3(-size.x * 0.4, size.y * 1.2, 0.0))
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(size.x, size.y * 2.0, size.z)
	shape.shape = box
	shape.position.y = size.y
	add_child(shape)
