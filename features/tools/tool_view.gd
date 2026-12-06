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
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.18)
	var steel: StandardMaterial3D = StandardMaterial3D.new()
	steel.albedo_color = Color(0.6, 0.62, 0.65)
	steel.metallic = 0.9
	steel.roughness = 0.35
	var handle: MeshInstance3D = MeshInstance3D.new()
	var handle_mesh: CylinderMesh = CylinderMesh.new()
	handle_mesh.top_radius = 0.014
	handle_mesh.bottom_radius = 0.016
	handle_mesh.height = 0.32
	handle.mesh = handle_mesh
	handle.material_override = wood
	handle.position = Vector3(0, 0.1, 0)
	add_child(handle)
	var head: MeshInstance3D = MeshInstance3D.new()
	var head_mesh: PrismMesh = PrismMesh.new()
	head_mesh.size = Vector3(0.025, 0.16, 0.025)
	head.mesh = head_mesh
	head.material_override = steel
	head.position = Vector3(0, 0.26, -0.06)
	head.rotation = Vector3(-PI * 0.5, 0, 0)
	add_child(head)
