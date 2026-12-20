class_name BeltArrows
extends Node3D
## The arrow marks along one conveyor belt (or the see-through belt shown
## while laying one). The arrows point along the node's -Z, from the belt's
## start to its end, and slide that way at `speed` m/s so you can see where
## the ice goes. Built by AutomationModels. Looks only, no game rules.
## Must NOT change game state.

## Metres between arrows (roughly; they spread evenly over the belt).
const SPACING: float = 0.9
const ARM_LENGTH: float = 0.34
const ARM_WIDTH: float = 0.08
const ARM_ANGLE: float = 0.7  # radians each arm leans back from across the belt

var _length: float = 0.0
var _speed: float = 0.0
var _offset: float = 0.0
var _material: Material = null
var _marks: Array[Node3D] = []


## Sets up arrows over `length` m in `material`, sliding at `speed` m/s
## (0 = still).
func setup(length: float, material: Material, speed: float) -> void:
	_material = material
	_speed = speed
	set_length(length)


## Stretches the arrows over a new length (the laying preview calls this as
## you aim). Keeps the slide going smoothly.
func set_length(length: float) -> void:
	_length = maxf(length, 0.0)
	var count: int = maxi(1, floori(_length / SPACING))
	while _marks.size() > count:
		var gone: Node3D = _marks.pop_back()
		gone.queue_free()
	while _marks.size() < count:
		_marks.append(_make_mark())
	_place_marks()


## Changes the arrows' look and slide speed (live line vs loose belt).
func set_style(material: Material, speed: float) -> void:
	_speed = speed
	if material == _material:
		return
	_material = material
	for mark: Node3D in _marks:
		for arm: Node in mark.get_children():
			(arm as MeshInstance3D).material_override = material


## Number of arrows drawn (tests).
func count() -> int:
	return _marks.size()


## The way the arrows point, in world space (tests): a unit vector along
## the belt.
func pointing() -> Vector3:
	return (-global_basis.z).normalized()


func _process(delta: float) -> void:
	if _speed <= 0.0 or _marks.is_empty():
		return
	_offset = fmod(_offset + delta * _speed, _length / _marks.size())
	_place_marks()


func _place_marks() -> void:
	var n: int = _marks.size()
	if n == 0 or _length <= 0.0:
		return
	var step: float = _length / n
	for i: int in n:
		_marks[i].position = Vector3(0.0, 0.0, -fmod((i + 0.5) * step + _offset, _length))


# One arrow: two arms meeting in a point toward -Z (the way ice rides).
func _make_mark() -> Node3D:
	var mark: Node3D = Node3D.new()
	add_child(mark)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(ARM_LENGTH, 0.025, ARM_WIDTH)
	for side: float in [-1.0, 1.0]:
		var arm: MeshInstance3D = MeshInstance3D.new()
		arm.mesh = mesh
		arm.material_override = _material
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Leaning each arm's outer end back (+Z) puts the point in front (-Z).
		arm.rotation.y = -side * ARM_ANGLE
		arm.position = Vector3(side * cos(ARM_ANGLE) * ARM_LENGTH * 0.5, 0.0, sin(ARM_ANGLE) * ARM_LENGTH * 0.5)
		mark.add_child(arm)
	return mark
