class_name BearFur
extends Node3D
## A bear's fur: the skin drawn again and again, each layer a little further
## out, with only the hairs left standing (bear_fur.gdshader). Bears further
## away have fewer layers and then none; the graphics level sets how many.
## The layers are one mesh, tied to the bear's bones. BearSkin makes this.
## Looks only. Must NOT change game state.

const SHADER: Shader = preload("res://features/village/bear_fur.gdshader")
const MESH: String = "res://assets/village/bear/bear_fur.res"
const FAR_MESH: String = "res://assets/village/bear/bear_fur_far.res"

## Meshes with many layers, shared by all bears.
static var _made: Dictionary[String, ArrayMesh] = {}

var _material: ShaderMaterial = ShaderMaterial.new()
var _skin: Skin = null
var _views: Array[MeshInstance3D] = []


## Fur for a bear `grow` times as big as the mesh, tinted by `tone`.
func _init(grow: float, tone: Color) -> void:
	name = "Fur"
	_material.shader = SHADER
	_material.set_shader_parameter(&"fur_length", BearSkin.LOOK.fur_length * grow)
	_material.set_shader_parameter(&"ends_at", BearSkin.LOOK.far_metres)
	_material.set_shader_parameter(&"tone", tone)


## Makes the layers for the graphics level; `skin` ties them to the bones of
## the skeleton above this node. Follows the level when it changes.
func build(skin: Skin) -> void:
	_skin = skin
	_layers()
	tree_entered.connect(func() -> void: GameSettings.current().changed.connect(_layers))
	tree_exiting.connect(func() -> void: GameSettings.current().changed.disconnect(_layers))


## Lies flat where the clothes of `wear` cover it.
func cover(wear: BearSkin.Wear) -> void:
	_material.set_shader_parameter(&"clothes", Vector3(float(wear == BearSkin.Wear.TRADER),
			float(wear == BearSkin.Wear.CREW), float(wear == BearSkin.Wear.ARTIST)))


func _layers() -> void:
	for view: MeshInstance3D in _views:
		view.queue_free()
	_views.clear()
	var look: BearLook = BearSkin.LOOK
	var level: int = GameSettings.current().preset().fur_detail
	_view(MESH, look.near_layers[level], 0.0, look.near_metres)
	_view(FAR_MESH, look.far_layers[level], look.near_metres, look.far_metres)


func _view(file: String, layers: int, from: float, to: float) -> void:
	if layers == 0:
		return
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = _with_layers(file, layers)
	view.skin = _skin
	view.material_override = _material
	view.visibility_range_begin = from
	view.visibility_range_end = to
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.set_meta(&"fur", true)
	add_child(view)
	view.skeleton = NodePath("../..")
	_views.append(view)


# The fur mesh in `file` repeated `count` times; each point's UV2.y says which layer
# (0..1) it is in.
static func _with_layers(file: String, count: int) -> ArrayMesh:
	var key: String = "%s %d" % [file, count]
	if _made.has(key):
		return _made[key]
	var one: Array = (load(file) as ArrayMesh).surface_get_arrays(0)
	var points: int = (one[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var all: Array = []
	all.resize(Mesh.ARRAY_MAX)
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		var many: PackedVector3Array = PackedVector3Array()
		for i: int in count:
			many.append_array(one[kind] as PackedVector3Array)
		all[kind] = many
	for kind: int in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_WEIGHTS]:
		var many: PackedFloat32Array = PackedFloat32Array()
		for i: int in count:
			many.append_array(one[kind] as PackedFloat32Array)
		all[kind] = many
	var colors: PackedColorArray = PackedColorArray()
	var covers: PackedVector2Array = PackedVector2Array()
	var bones: PackedInt32Array = PackedInt32Array()
	for i: int in count:
		colors.append_array(one[Mesh.ARRAY_COLOR] as PackedColorArray)
		covers.append_array(one[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
		bones.append_array(one[Mesh.ARRAY_BONES] as PackedInt32Array)
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_TEX_UV] = covers
	all[Mesh.ARRAY_BONES] = bones
	var spots: PackedVector2Array = PackedVector2Array()
	var index: PackedInt32Array = PackedInt32Array()
	var smock: PackedVector2Array = one[Mesh.ARRAY_TEX_UV2]
	var corners: PackedInt32Array = one[Mesh.ARRAY_INDEX]
	for i: int in count:
		for p: Vector2 in smock:
			spots.append(Vector2(p.x, (i + 1.0) / count))
		for c: int in corners:
			index.append(c + i * points)
	all[Mesh.ARRAY_TEX_UV2] = spots
	all[Mesh.ARRAY_INDEX] = index
	var out: ArrayMesh = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_made[key] = out
	return out
