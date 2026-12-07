class_name RappelView
extends Node3D
## Draws every rope in RappelService.ropes (rebuilt when the list changes)
## and turns "E on a hook" into request_remove_rope().
## READ-ONLY: listens to ropes_changed, calls request_*.

var _service: RappelService = null
var _rope_mat: StandardMaterial3D = StandardMaterial3D.new()
var _metal_mat: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	_rope_mat.albedo_color = Color(0.85, 0.35, 0.12)  # bright climbing rope
	_rope_mat.roughness = 0.9
	_metal_mat.albedo_color = Color(0.55, 0.57, 0.6)
	_metal_mat.metallic = 0.8
	_metal_mat.roughness = 0.35


## Connects to the service and draws its current ropes.
func bind(service: RappelService) -> void:
	_service = service
	_service.ropes_changed.connect(_rebuild)
	_rebuild(_service.ropes)


## Number of rope nodes shown (tests).
func shown_count() -> int:
	return get_child_count()


func _rebuild(ropes: Array[Dictionary]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for i: int in ropes.size():
		var top: Vector3 = ropes[i]["top"]
		var bottom: float = ropes[i]["bottom"]
		var rope: Rope = Rope.new()
		add_child(rope)
		rope.setup(i, top, bottom, _service.config.climb_speed, _service.config.top_extra, _rope_mat, _metal_mat)
		rope.pull_up_requested.connect(_service.request_remove_rope)
