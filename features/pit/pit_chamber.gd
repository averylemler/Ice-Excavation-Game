class_name PitChamber
extends Node3D
## The cave under the pit: dig through the last ice and you drop (slowly, see
## PlayerController.fall_speed_limit) into a round rock chamber where the
## pit's giant final find stands at near life-size (PitConfig.final_find_scale).
## Walk up to it and press E to claim it (PitService.request_claim_final); a
## rope beacon by the wall takes you back up to camp.
## Built in pit space (same transform as PitTerrain), placeholder rock shapes,
## layer WORLD. Hidden (not drawn) until the camera is down in the last layer,
## and the big model is only made the first time it is shown, so it costs
## nothing up top. Must NOT change game state: it only signals up.

## The local player pressed E on the find's plaque.
signal claim_requested()
## The local player pressed E on the rope beacon.
signal way_up_requested()

const SEGMENTS: int = 96
const WALL_THICKNESS: float = 1.0
## The ceiling reaches this far in under the ice's edge, so no crack shows.
const CEILING_OVERLAP: float = 0.3
## Extra room (m) past the widest bottom rim.
const RIM_CLEARANCE: float = 2.0
const LIGHT_COUNT: int = 4

@export var rock_material: Material

var _config: PitConfig = null
var _definition: SpecimenDefinition = null
var _centre: Vector2 = Vector2.ZERO
var _radius: float = 0.0
var _ceiling: float = 0.0
var _floor: float = 0.0
var _show_below: float = 0.0
var _model: Node3D = null
var _plaque: Interactable = null
var _claimed: bool = false


## Pit-space room the chamber needs for this find: (radius, height).
static func room(config: PitConfig, definition: SpecimenDefinition) -> Vector2:
	var size: Vector3 = definition.block_size * config.final_find_scale if definition != null else Vector3.ONE * 10.0
	var rim: float = PitOutline.radius_range(config).y * config.rim_scale(0.0) + RIM_CLEARANCE
	var radius: float = maxf(rim, Vector2(size.x, size.z).length() * 0.5 + config.chamber_margin)
	return Vector2(radius, size.y + config.chamber_headroom)


## (Re)builds the chamber for a pit whose final find is `definition` (null = an
## empty cave).
func build(config: PitConfig, definition: SpecimenDefinition) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_config = config
	_definition = definition
	_model = null
	_claimed = false
	var r: Vector2 = room(config, definition)
	_radius = r.x
	_ceiling = PitSurroundings.ceiling_y(config)
	_floor = _ceiling - r.y
	_centre = PitOutline.centre(config)
	_show_below = config.layer_top(config.layers.size() - 1) if not config.layers.is_empty() else config.depth()
	_build_rock()
	_build_lights()
	_build_props()
	visible = false


## True if a pit-space point is inside the chamber (below the ice).
func contains(p: Vector3) -> bool:
	return p.y < _ceiling and p.y > _floor - 1.0 and Vector2(p.x, p.z).distance_to(_centre) < _radius


## Pit-space spot on the chamber floor beside the find (cheat `chamber`).
func floor_spot() -> Vector3:
	return Vector3(_centre.x, _floor + 0.2, _centre.y + _radius * 0.75)


## Shows the chamber only when the camera (pit space) is deep enough to see it.
func update_view(camera_pit: Vector3) -> void:
	var show: bool = camera_pit.y < _show_below
	if show and _model == null and _definition != null:
		_make_model()
	visible = show


## Marks the find as claimed (prompt changes; on every PC).
func set_claimed(claimed: bool) -> void:
	_claimed = claimed
	if _plaque != null:
		_plaque.prompt = _plaque_prompt()


## Lines for the debug overlay's pit panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["chamber r %.1f m, floor %.1f m, %s, model %s" % [_radius, _floor,
		"shown" if visible else "hidden", "made" if _model != null else "not made"]])


func _plaque_prompt() -> String:
	var title: String = _definition.display_name if _definition != null else "the find"
	return "%s (claimed)" % title if _claimed else "Press E to claim %s" % title


func _make_model() -> void:
	_model = FindModels.display_model(_definition, 0.0)
	_model.name = "FinalFind"
	_model.scale *= _config.final_find_scale
	var bounds: AABB = FindModels.visual_bounds(_model)
	var bottom: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	_model.position = Vector3(_centre.x, _floor, _centre.y) - bottom
	add_child(_model)


func _build_rock() -> void:
	var ceiling: PackedVector3Array = PackedVector3Array()
	var wall: PackedVector3Array = PackedVector3Array()
	var ground: PackedVector3Array = PackedVector3Array()
	var s_bottom: float = _config.rim_scale(_ceiling)
	var outer: float = _radius + WALL_THICKNESS
	var mid: Vector3 = Vector3(_centre.x, _floor, _centre.y)
	for i: int in SEGMENTS:
		var a0: float = TAU * i / SEGMENTS
		var a1: float = TAU * (i + 1) / SEGMENTS
		var in0: Vector3 = _at(a0, PitOutline.radius_at(_config, a0) * s_bottom - CEILING_OVERLAP, _ceiling)
		var in1: Vector3 = _at(a1, PitOutline.radius_at(_config, a1) * s_bottom - CEILING_OVERLAP, _ceiling)
		var out0: Vector3 = _at(a0, outer, _ceiling)
		var out1: Vector3 = _at(a1, outer, _ceiling)
		ceiling.append_array(PackedVector3Array([in0, in1, out1, in0, out1, out0]))  # seen from below
		ceiling.append_array(PackedVector3Array([in0, out1, in1, in0, out0, out1]))  # and from above
		var t0: Vector3 = _at(a0, _radius, _ceiling)
		var t1: Vector3 = _at(a1, _radius, _ceiling)
		var b0: Vector3 = _at(a0, _radius, _floor)
		var b1: Vector3 = _at(a1, _radius, _floor)
		wall.append_array(PackedVector3Array([t0, t1, b1, t0, b1, b0]))  # seen from inside
		ground.append_array(PackedVector3Array([mid, b0, b1]))  # seen from above
	_faces_body("Ceiling", ceiling)
	_faces_body("Wall", wall)
	_faces_body("Floor", ground)


func _build_lights() -> void:
	for i: int in LIGHT_COUNT:
		var a: float = TAU * (i + 0.5) / LIGHT_COUNT
		var light: OmniLight3D = OmniLight3D.new()
		light.position = _at(a, _radius * 0.7, lerpf(_floor, _ceiling, 0.35))
		light.omni_range = _radius * 1.6
		light.light_energy = _config.chamber_light_energy
		light.light_color = Color(0.75, 0.88, 1.0)
		light.shadow_enabled = false
		add_child(light)


# The claim plaque in front of the find, and the rope beacon by the wall.
func _build_props() -> void:
	var size: Vector3 = _definition.block_size * _config.final_find_scale if _definition != null else Vector3.ONE
	_plaque = _prop("ClaimPlaque", Vector3(_centre.x, _floor, _centre.y + size.z * 0.5 + 2.0),
			Vector3(1.4, 1.1, 0.4), Color(0.85, 0.7, 0.3), _plaque_prompt())
	_plaque.interacted.connect(claim_requested.emit)
	var rope: Interactable = _prop("RopeUp", Vector3(_centre.x, _floor, _centre.y + _radius - 1.5),
			Vector3(0.5, 3.0, 0.5), Color(1.0, 0.55, 0.15), "Press E to climb the rope back to camp")
	rope.interacted.connect(way_up_requested.emit)


func _prop(node_name: String, base: Vector3, size: Vector3, color: Color, prompt: String) -> Interactable:
	var prop: Interactable = Interactable.new()
	prop.name = node_name
	prop.prompt = prompt
	prop.position = base + Vector3.UP * size.y * 0.5
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.6
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	prop.add_child(view)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	prop.add_child(col)
	add_child(prop)
	return prop


func _at(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(_centre.x + cos(angle) * radius, y, _centre.y + sin(angle) * radius)


func _faces_body(node_name: String, faces: PackedVector3Array) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in faces:
		st.set_uv(Vector2(v.x, v.z) * 0.25 + Vector2(0.0, v.y * 0.25))
		st.add_vertex(v)
	st.generate_normals()
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = st.commit()
	view.material_override = rock_material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	body.add_child(view)
	body.add_child(col)
	add_child(body)
