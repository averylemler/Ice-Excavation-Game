class_name OwlCurator
extends Node3D
## The snowy owl who runs the museum (placeholder model built from shapes):
## stands on a perch, wears little round glasses, turns its head, and says
## things in a speech bubble. Faces +z. Cosmetic only.
## Must NOT change game state.

const WHITE: Color = Color(0.97, 0.97, 0.95)
const SPECKLE: Color = Color(0.3, 0.28, 0.26)
const EYE: Color = Color(1.0, 0.82, 0.15)
const DARK: Color = Color(0.05, 0.05, 0.05)
const WOOD: Color = Color(0.45, 0.3, 0.18)
const BRASS: Color = Color(0.8, 0.65, 0.3)

## Set before adding to the tree: a model scene to show instead of shapes.
var model: PackedScene = null
## The text showing right now ("" when quiet).
var speaking: String = ""

var _time: float = 0.0
var _head: Node3D = Node3D.new()
var _owl: Node3D = Node3D.new()
var _bubble: Label3D = Label3D.new()
var _speak_left: float = 0.0


func _ready() -> void:
	_build()


func _process(delta: float) -> void:
	_time += delta
	_head.rotation.y = sin(_time * 0.4) * (0.6 if _head != _owl else 0.35) + (sin(_time * 2.3) * 0.15 if _speak_left > 0.0 else 0.0)
	_owl.position.y = (1.15 if model == null else 1.12) + (absf(sin(_time * 6.0)) * 0.03 if _speak_left > 0.0 else 0.0)
	if _speak_left > 0.0:
		_speak_left -= delta
		if _speak_left <= 0.0:
			_bubble.visible = false
			speaking = ""


## Shows `text` in a speech bubble for `seconds`.
func say(text: String, seconds: float) -> void:
	speaking = text
	_bubble.text = text
	_bubble.visible = true
	_speak_left = seconds


func _build() -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.85)
	ShapeKit.cylinder(self, 0.05, 0.07, 1.1, wood, Vector3(0.0, 0.55, 0.0))  # perch post
	ShapeKit.box(self, Vector3(0.5, 0.06, 0.12), wood, Vector3(0.0, 1.12, 0.0))  # perch bar
	ShapeKit.cylinder(self, 0.25, 0.3, 0.06, wood, Vector3(0.0, 0.03, 0.0))
	add_child(_owl)
	if model != null:  # the whole model turns, it has no separate head
		_head.free()
		_head = _owl
		_owl.add_child(model.instantiate())
		_build_bubble()
		return
	var white: StandardMaterial3D = ShapeKit.mat(WHITE, 0.95)
	var speckle: StandardMaterial3D = ShapeKit.mat(SPECKLE, 0.95)
	var dark: StandardMaterial3D = ShapeKit.mat(DARK, 0.3)
	ShapeKit.sphere(_owl, Vector3(0.34, 0.42, 0.3), white, Vector3(0.0, 0.2, 0.0))  # body
	for x: float in [-0.17, 0.17]:
		var wing: MeshInstance3D = ShapeKit.sphere(_owl, Vector3(0.1, 0.32, 0.24), white, Vector3(x, 0.19, -0.02))
		wing.rotation.z = signf(x) * 0.2
		ShapeKit.box(_owl, Vector3(0.05, 0.03, 0.07), dark, Vector3(x * 0.4, 0.0, 0.08))  # talons
	for i: int in 7:  # speckles
		ShapeKit.sphere(_owl, Vector3(0.035, 0.02, 0.02), speckle,
				Vector3(-0.09 + (i % 4) * 0.06, 0.12 + float(i >> 2) * 0.09, 0.145))
	_head.position = Vector3(0.0, 0.47, 0.0)
	_owl.add_child(_head)
	ShapeKit.sphere(_head, Vector3(0.3, 0.26, 0.27), white, Vector3.ZERO)
	for x: float in [-0.065, 0.065]:
		ShapeKit.sphere(_head, Vector3(0.075, 0.075, 0.03), ShapeKit.mat(EYE, 0.3, 0.3), Vector3(x, 0.02, 0.125))
		ShapeKit.sphere(_head, Vector3(0.035, 0.035, 0.02), dark, Vector3(x, 0.02, 0.14))
		var rim: MeshInstance3D = ShapeKit.add(_head, _ring(0.05), ShapeKit.mat(BRASS, 0.3), Vector3(x, 0.02, 0.15))
		rim.rotation.x = PI * 0.5  # glasses
		ShapeKit.sphere(_head, Vector3(0.05, 0.08, 0.04), white, Vector3(x * 1.7, 0.12, 0.02))  # tufts
	var beak: MeshInstance3D = ShapeKit.cylinder(_head, 0.0, 0.025, 0.06, dark, Vector3(0.0, -0.04, 0.14))
	beak.rotation.x = PI
	_build_bubble()


func _build_bubble() -> void:
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font_size = 30
	_bubble.pixel_size = 0.0035
	_bubble.outline_size = 8
	_bubble.width = 900.0
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.position = Vector3(0.0, 2.25, 0.0)
	UiStyle.sign_text(_bubble, false, UiStyle.config().cream)
	_bubble.visible = false
	add_child(_bubble)


static func _ring(radius: float) -> TorusMesh:
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = radius * 0.8
	torus.outer_radius = radius
	torus.rings = 12
	torus.ring_segments = 6
	return torus
