class_name SignTag
extends Node3D
## A floating world sign (Avery's UI pass): the first line of `text` as a
## Lilita One heading, the other lines in Quicksand underneath, on a rounded
## backing that always grows to fit the text. Faces the camera and only shows
## within UiStyle's `sign_show_distance` (fading out over `sign_fade`), unless
## `always_show` is set. Used over bears, robots and machines.
## Must NOT contain game logic.

## Heading colour (cream, ice blue, green or white).
@export var accent: Color = UiStyle.config().cream:
	set(value):
		accent = value
		_heading.modulate = value
## True: never hidden by distance (name tags).
@export var always_show: bool = false
## The sign's text; the first line is the heading.
@export_multiline var text: String = "":
	set(value):
		if value != text:
			text = value
			_layout()

var _heading: Label3D = Label3D.new()
var _body: Label3D = Label3D.new()
var _backing: MeshInstance3D = MeshInstance3D.new()
var _material: ShaderMaterial = ShaderMaterial.new()
var _size: Vector2 = Vector2.ZERO
var _shown: float = -1.0


## Makes a sign at `at` under `parent` showing `value`.
static func make(parent: Node3D, at: Vector3, value: String, accent_color: Color = UiStyle.config().cream) -> SignTag:
	var tag: SignTag = SignTag.new()
	tag.position = at
	parent.add_child(tag)
	tag.accent = accent_color
	tag.text = value
	return tag


func _init() -> void:
	var style: UiStyleConfig = UiStyle.config()
	for label: Label3D in [_heading, _body]:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = style.sign_pixel_size
		label.double_sided = true
		label.sorting_offset = 0.05
		label.render_priority = 2
		label.outline_render_priority = 1
		add_child(label)
	_heading.font_size = style.sign_font_size
	_body.font_size = roundi(style.sign_font_size * 0.72)
	UiStyle.sign_text(_heading, true, style.cream)
	UiStyle.sign_text(_body, false, style.white)
	_material.shader = preload("res://core/sign_backing.gdshader")
	_material.set_shader_parameter(&"fill", style.sign_backing)
	_material.set_shader_parameter(&"border", style.sign_border)
	_material.render_priority = 0
	_backing.mesh = QuadMesh.new()
	_backing.material_override = _material
	_backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_backing)


## The backing's size (m), text plus padding; for tests.
func backing_size() -> Vector2:
	return _size


## True if the text fits inside the backing; for tests.
func text_fits() -> bool:
	var head: Vector2 = UiStyle.text_size_3d(_heading)
	var body: Vector2 = UiStyle.text_size_3d(_body) if _body.text != "" else Vector2.ZERO
	return maxf(head.x, body.x) <= _size.x + 0.0001 and head.y + body.y <= _size.y + 0.0001


func _layout() -> void:
	var lines: PackedStringArray = text.split("\n")
	_heading.text = lines[0] if lines.size() > 0 else ""
	if lines.size() > 0:
		lines.remove_at(0)
	_body.text = "\n".join(lines)
	_body.visible = _body.text != ""
	var pad: float = UiStyle.config().sign_padding
	var head: Vector2 = UiStyle.text_size_3d(_heading)
	var body: Vector2 = UiStyle.text_size_3d(_body) if _body.visible else Vector2.ZERO
	_size = Vector2(maxf(head.x, body.x) + pad * 2.0, head.y + body.y + pad * 2.0)
	# Heading on top, body under it; the sign's origin is the backing's centre.
	var top: float = _size.y * 0.5 - pad
	_heading.position = Vector3(0.0, top - head.y * 0.5, 0.0)
	_body.position = Vector3(0.0, top - head.y - body.y * 0.5, 0.0)
	(_backing.mesh as QuadMesh).size = _size
	_material.set_shader_parameter(&"size", _size)
	_material.set_shader_parameter(&"radius", minf(0.08, _size.y * 0.3))
	_backing.visible = text != ""
	_shown = -1.0


func _process(_delta: float) -> void:
	var shown: float = 1.0
	if not always_show:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera == null:
			return
		var style: UiStyleConfig = UiStyle.config()
		var distance: float = camera.global_position.distance_to(global_position)
		shown = clampf((style.sign_show_distance - distance) / maxf(style.sign_fade, 0.01), 0.0, 1.0)
	if is_equal_approx(shown, _shown):
		return
	_shown = shown
	for label: Label3D in [_heading, _body]:
		label.modulate.a = shown
		label.outline_modulate.a = shown
		label.visible = shown > 0.0 and label.text != ""
	_material.set_shader_parameter(&"fade", shown)
	_backing.visible = shown > 0.0 and text != ""
