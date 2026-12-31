class_name GoalMarker
extends Node3D
## A gold arrow that bobs over the place the next goal is at (the mound, the
## bear's stand, the shop, the tent), seen through anything in between.
## READ-ONLY: PitSiteGuide moves it.

const GOLD: Color = Color(1.0, 0.68, 0.12)
const BOB: float = 0.15

var _arrow: Node3D = Node3D.new()
var _time: float = 0.0


func _ready() -> void:
	name = "GoalMarker"
	add_child(_arrow)
	for part: Array in [[0.24, 0.0, 0.4, 0.0], [0.09, 0.09, 0.4, 0.38]]:
		var mesh: CylinderMesh = CylinderMesh.new()
		mesh.top_radius = part[0]
		mesh.bottom_radius = part[1]
		mesh.height = part[2]
		var node: MeshInstance3D = ShapeKit.add(_arrow, mesh, _gold(), Vector3(0.0, part[3] as float, 0.0))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Shows the arrow over `at` (world), or hides it if `at` isn't finite.
func point_at(at: Vector3) -> void:
	visible = at.is_finite()
	if visible:
		global_position = at


func _process(delta: float) -> void:
	_time += delta
	_arrow.position.y = sin(_time * 3.0) * BOB
	_arrow.rotation.y = _time


static func _gold() -> StandardMaterial3D:
	var m: StandardMaterial3D = ShapeKit.mat(GOLD)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	m.disable_fog = true
	return m
