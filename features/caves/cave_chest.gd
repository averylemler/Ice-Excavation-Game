class_name CaveChest
extends Interactable
## One cave's treasure chest (placeholder shapes): a wooden chest with a
## warm light that glows through the ice. E asks to open it (the view passes
## that to CaveService). Shows open or closed. Must NOT give rewards itself.

const SIZE: Vector3 = Vector3(0.8, 0.45, 0.5)
const WOOD: Color = Color(0.45, 0.28, 0.14)
const GOLD: Color = Color(0.95, 0.75, 0.25)
## An open chest's light, as a share of a closed one's.
const OPEN_LIGHT: float = 0.25

## Index of the cave this chest is in.
var index: int = -1

var _lid: Node3D = Node3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _gem: MeshInstance3D = null
var _base_energy: float = 1.0


## Builds the shapes, collision and light. Call once after adding to the tree.
func build(config: CaveConfig) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.85)
	var gold: StandardMaterial3D = ShapeKit.mat(GOLD, 0.35)
	ShapeKit.box(self, SIZE, wood, Vector3(0.0, SIZE.y * 0.5, 0.0))
	for x: float in [-SIZE.x * 0.5 + 0.06, SIZE.x * 0.5 - 0.06]:
		ShapeKit.box(self, Vector3(0.05, SIZE.y + 0.01, SIZE.z + 0.02), gold, Vector3(x, SIZE.y * 0.5, 0.0))
	_lid.position = Vector3(0.0, SIZE.y, -SIZE.z * 0.5)  # hinge at the back
	add_child(_lid)
	ShapeKit.box(_lid, Vector3(SIZE.x, 0.14, SIZE.z), wood, Vector3(0.0, 0.07, SIZE.z * 0.5))
	ShapeKit.box(_lid, Vector3(0.12, 0.1, 0.03), gold, Vector3(0.0, 0.02, SIZE.z + 0.01))
	_gem = ShapeKit.sphere(self, Vector3.ONE * 0.16, ShapeKit.mat(config.light_color, 0.2, 2.5), Vector3(0.0, SIZE.y + 0.05, 0.0))
	_gem.visible = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = SIZE + Vector3(0.0, 0.15, 0.0)
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	add_child(shape)
	_light.light_color = config.light_color
	_base_energy = config.light_energy
	_light.omni_range = config.light_range
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, SIZE.y + 0.4, 0.0)
	add_child(_light)
	set_opened(false, "")


## Shows the chest open (lid up, the reward's name, dim light) or closed.
func set_opened(is_open: bool, reward: String) -> void:
	_lid.rotation.x = -1.9 if is_open else 0.0
	_gem.visible = is_open
	_light.light_energy = _base_energy * (OPEN_LIGHT if is_open else 1.0)
	prompt = "Empty chest" if is_open else "Press E to open the chest"
	if is_open and reward != "":
		prompt = "Empty chest (it held %s)" % reward


## True while closed.
func is_closed() -> bool:
	return prompt.begins_with("Press")
