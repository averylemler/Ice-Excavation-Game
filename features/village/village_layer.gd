class_name VillageLayer
extends Node3D
## One material of a building (its ice, timber, snow, windows or icicles),
## drawn in one go: rounded blocks up close, plain ones from far away. Shows
## the parts one by one as the building goes up. Cosmetic.

## Blocks are drawn with rounded edges up to this far away (m); small things
## (icicles) are drawn only up to there.
const NEAR: float = 26.0

## The multimesh shown up close (tests count its instances).
var close_up: MultiMeshInstance3D = null

var _multis: Array[MultiMesh] = []
var _after: PackedInt32Array = PackedInt32Array()  # ice blocks that lie below each part


## Shows `parts` (bottom to top) as `mesh`; `far_mesh` replaces it from far
## away (null = nothing does, `mesh` itself = always the same one). `under`
## = the building's ice blocks, so parts go on as the walls reach them.
func setup(parts: Array[Transform3D], under: Array[Transform3D], mesh: Mesh, far_mesh: Mesh, material: Material,
		shadows: bool = true) -> void:
	var below: int = 0
	for part: Transform3D in parts:
		while below < under.size() and under[below].origin.y < part.origin.y:
			below += 1
		_after.append(below)
	close_up = _add("Near", parts, mesh, material, shadows and far_mesh == mesh)
	if far_mesh == mesh:
		return
	close_up.visibility_range_end = NEAR
	if far_mesh == null:
		return
	_add("Far", parts, far_mesh, material, shadows).visibility_range_begin = NEAR
	if shadows:  # up close the plain blocks still throw the shadows: far fewer triangles
		var shade: MultiMeshInstance3D = _add("Shade", parts, far_mesh, material, true)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.visibility_range_end = NEAR


## Shows the parts that belong on the first `count` ice blocks.
func show_up_to(count: int) -> void:
	for multi: MultiMesh in _multis:
		multi.visible_instance_count = _after.bsearch(count, false)


## Shows exactly the first `count` parts.
func show_first(count: int) -> void:
	for multi: MultiMesh in _multis:
		multi.visible_instance_count = count


func _add(called: String, parts: Array[Transform3D], mesh: Mesh, material: Material, shadows: bool) -> MultiMeshInstance3D:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = parts.size()
	for i: int in parts.size():
		multi.set_instance_transform(i, parts[i])
		multi.set_instance_custom_data(i, Color(fposmod(sin(i * 12.9898 + parts.size()) * 43758.5453, 1.0), 0.0, 0.0))
	_multis.append(multi)
	var view: MultiMeshInstance3D = MultiMeshInstance3D.new()
	view.name = called
	view.multimesh = multi
	view.material_override = material
	if not shadows:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	return view
