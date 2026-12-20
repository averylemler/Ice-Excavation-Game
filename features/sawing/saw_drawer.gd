class_name SawDrawer
extends Node3D
## On the local player, while a saw is held: hold the tool button and drag
## across the ice to draw a line (shown on the ice), let go and the saw
## works along it at the saw's speed (the line darkens behind it), then
## asks SawService to cut it. A line stays on one thing: the pit's ice or
## one loose block. Made by levels/pit_site_sawing.gd.
## Must NOT change ice; only SawService.request_saw_line().

## A hint for the HUD's message line.
signal message(text: String)

## Seconds between "drag to draw" hints.
const HINT_SECONDS: float = 6.0
## The drawn line floats this far above the ice (m) so it isn't hidden in it.
const LINE_LIFT: float = 0.008

var config: SawConfig = null

var _service: SawService = null
var _tool_user: ToolUser = null
var _camera: Camera3D = null
var _mesh: ImmediateMesh = ImmediateMesh.new()
var _points: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _target: int = -1  # -1 = the pit's ice, otherwise a block id
var _drawing: bool = false
var _cutting: bool = false
var _progress: float = 0.0
var _length: float = 0.0
var _tool: ToolDefinition = null
var _stroke_left: float = 0.0
var _hint_left: float = 0.0


## Follows `player`'s held tool and camera.
func bind(service: SawService, player: PlayerController) -> void:
	_service = service
	config = service.config
	_tool_user = player.tool_user
	_camera = player.camera
	top_level = true
	global_transform = Transform3D.IDENTITY
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = "Line"
	view.mesh = _mesh
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	view.material_override = mat
	add_child(view)


## True while a line is being drawn or cut.
func is_busy() -> bool:
	return _drawing or _cutting


## Shows a line as if drawn (and `progress` m of it already cut), without
## cutting anything. For screenshots and tests.
func show_preview(points_world: PackedVector3Array, normals_world: PackedVector3Array, progress: float) -> void:
	_points = points_world
	_normals = normals_world
	_length = SawLine.length(points_world)
	_progress = progress
	_cutting = progress > 0.0
	_redraw()
	_cutting = false


## Lines for the debug overlay's saw panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["drawer: %s, %d points, %.2f / %.2f m, on %s" % [
		"cutting" if _cutting else ("drawing" if _drawing else "idle"), _points.size(), _progress, _length,
		"pit" if _target < 0 else "block %d" % _target]])


func _process(delta: float) -> void:
	_hint_left = maxf(0.0, _hint_left - delta)
	var tool: ToolDefinition = _tool_user.tool if _tool_user != null else null
	var ready_to_saw: bool = tool != null and tool.cuts_lines() and _tool_user.is_active() \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and GameSession.is_active()
	if _cutting:
		if tool != _tool:
			_clear()  # switched tools: the cut stops
		else:
			_advance(delta)
		return
	if not ready_to_saw:
		if _drawing:
			_clear()
		return
	var pressed: bool = Input.is_action_pressed(InputActions.USE_TOOL)
	if _drawing:
		if pressed:
			_extend()
		else:
			_finish(tool)
	elif pressed:
		var hit: Dictionary = _aim()
		if not hit.is_empty():
			_drawing = true
			_target = hit["target"]
			_points = PackedVector3Array([hit["position"] as Vector3])
			_normals = PackedVector3Array([hit["normal"] as Vector3])
			_length = 0.0
			_redraw()


# Adds the point under the crosshair if it is far enough from the last one.
func _extend() -> void:
	var hit: Dictionary = _aim()
	if hit.is_empty() or hit["target"] != _target:
		return
	var p: Vector3 = hit["position"]
	var step: float = p.distance_to(_points[_points.size() - 1])
	if step < config.point_spacing:
		return
	if _length + step > config.max_line_length:
		_finish(_tool_user.tool)
		return
	_points.append(p)
	_normals.append(hit["normal"] as Vector3)
	_length += step
	_redraw()


func _finish(tool: ToolDefinition) -> void:
	_drawing = false
	if _length < config.min_line_length:
		_clear()
		if _hint_left <= 0.0:
			_hint_left = HINT_SECONDS
			message.emit("Saws cut lines: hold the button and drag across the ice, then let go.")
		return
	_cutting = true
	_tool = tool
	_progress = 0.0
	_stroke_left = 0.0


# The saw works along the line; at its end the cut is sent.
func _advance(delta: float) -> void:
	_progress = minf(_length, _progress + _tool.saw_speed * delta)
	_stroke_left -= delta
	if _stroke_left <= 0.0:
		_stroke_left = config.stroke_seconds
		_tool_user.play_stroke()
	_redraw()
	if _progress >= _length:
		_service.request_saw_line(_points, _normals, _tool.id, _target)
		_clear()


func _clear() -> void:
	_drawing = false
	_cutting = false
	_points.clear()
	_normals.clear()
	_length = 0.0
	_progress = 0.0
	_mesh.clear_surfaces()


# What the crosshair is on within the saw's reach: {"position", "normal",
# "target"} (target -1 = pit ice, else a block id), or {} if not ice.
func _aim() -> Dictionary:
	var reach: float = _tool_user.current_stats()[StatIds.REACH]
	var from: Vector3 = _camera.global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, from - _camera.global_basis.z * reach, PhysicsLayers.ICE | PhysicsLayers.WORLD)
	var hit: Dictionary = _camera.get_world_3d().direct_space_state.intersect_ray(query)
	var collider: CollisionObject3D = hit.get("collider") as CollisionObject3D
	if collider == null:
		return {}
	if collider.has_meta(&"ice_block_id"):
		return {"position": hit["position"], "normal": hit["normal"], "target": collider.get_meta(&"ice_block_id")}
	if collider.collision_layer & PhysicsLayers.ICE == 0:
		return {}
	return {"position": hit["position"], "normal": hit["normal"], "target": -1}


# A flat ribbon along the line, lying on the ice; the part already cut is dark.
func _redraw() -> void:
	_mesh.clear_surfaces()
	if _points.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = config.line_width * 0.5
	var along: float = 0.0
	for i: int in range(1, _points.size()):
		var n: Vector3 = (_normals[i - 1] + _normals[i]).normalized()
		var a: Vector3 = _points[i - 1] + n * LINE_LIFT
		var b: Vector3 = _points[i] + n * LINE_LIFT
		var side: Vector3 = (b - a).cross(n).normalized() * half
		var color: Color = config.cut_color if _cutting and along < _progress else config.line_color
		along += _points[i - 1].distance_to(_points[i])
		for p: Vector3 in [a - side, a + side, b + side, a - side, b + side, b - side]:
			_mesh.surface_set_color(color)
			_mesh.surface_add_vertex(p)
	_mesh.surface_end()
