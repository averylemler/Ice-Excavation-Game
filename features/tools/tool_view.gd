class_name ToolView
extends Node3D
## First-person look of the held tool: a placeholder ice pick built from
## primitives, plus the swing animation. Purely cosmetic. Must NOT affect gameplay.

@export var tool_user: ToolUser

var _tween: Tween = null
var _rest: Transform3D = Transform3D.IDENTITY


func _ready() -> void:
	_build_placeholder_pick()
	_rest = transform
	tool_user.swung.connect(_on_swung)


func _on_swung(_tool: ToolDefinition, _hit: bool, precise: bool) -> void:
	if _tween != null:
		_tween.kill()
	transform = _rest
	_tween = create_tween()
	var swing: float = 0.4 if precise else 0.9  # gentle chips are a small tap
	_tween.tween_property(self, "rotation:x", _rest.basis.get_euler().x - swing, 0.06)
	_tween.tween_property(self, "rotation:x", _rest.basis.get_euler().x, 0.14)


func _build_placeholder_pick() -> void:
	var wood: StandardMaterial3D = _material(Color(0.5, 0.33, 0.18), 0.7, 0.0)
	var grip: StandardMaterial3D = _material(Color(0.12, 0.1, 0.09), 0.9, 0.0)
	var steel: StandardMaterial3D = _material(Color(0.62, 0.64, 0.68), 0.3, 0.9)
	var handle_mesh: CylinderMesh = CylinderMesh.new()
	handle_mesh.top_radius = 0.013
	handle_mesh.bottom_radius = 0.016
	handle_mesh.height = 0.36
	_part(handle_mesh, wood, Vector3(0, 0.1, 0), Vector3.ZERO)
	var grip_mesh: CylinderMesh = CylinderMesh.new()
	grip_mesh.top_radius = 0.019
	grip_mesh.bottom_radius = 0.019
	grip_mesh.height = 0.12
	_part(grip_mesh, grip, Vector3(0, -0.02, 0), Vector3.ZERO)
	var collar: BoxMesh = BoxMesh.new()
	collar.size = Vector3(0.04, 0.05, 0.05)
	_part(collar, steel, Vector3(0, 0.28, 0), Vector3.ZERO)
	var spike: CylinderMesh = CylinderMesh.new()  # the pointed end, aimed forward
	spike.top_radius = 0.0
	spike.bottom_radius = 0.016
	spike.height = 0.15
	_part(spike, steel, Vector3(0, 0.28, -0.1), Vector3(-PI * 0.5, 0, 0))
	var adze: BoxMesh = BoxMesh.new()  # the flat back end
	adze.size = Vector3(0.035, 0.012, 0.09)
	_part(adze, steel, Vector3(0, 0.285, 0.065), Vector3(0.15, 0, 0))


func _part(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _material(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m
