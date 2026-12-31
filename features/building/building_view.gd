class_name BuildingView
extends Node3D
## Shows what the team built around camp (BuildingService): lampposts that
## glow after dark, hole covers that flip up like a trap door, plank bridges
## and decor. E on a lamp or decor takes it down; E on a hole
## cover opens or closes it (aim at the hole or the raised planks).
## Every piece's body carries meta "building_index" so X can take
## it down. Rebuilt whenever the list changes (it is short).
## READ-ONLY view: only calls request_* on the service.

## The raised planks of an open cover stand across the hole from you, just out
## of arm's reach: E on them works from this much (m) in front of them.
const RAISED_REACH: float = 1.0

var _service: BuildingService = null
var _lights: Array[OmniLight3D] = []
var _light_wait: float = 0.0


## Follows the service. Called once by the level.
func bind(service: BuildingService) -> void:
	_service = service
	service.pieces_changed.connect(func(_loaded: bool) -> void: _rebuild())
	_rebuild()


func _process(delta: float) -> void:
	_light_wait -= delta
	if _light_wait > 0.0:
		return
	_light_wait = 0.5
	var dark: float = GameSession.day_night.darkness() if GameSession.day_night != null else 0.0
	for lamp: OmniLight3D in _lights:
		lamp.light_energy = _service.config.lamp_energy * dark
		lamp.visible = dark > 0.02


## Lines for the debug overlay.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["shown: %d pieces, %d lights" % [get_child_count(), _lights.size()]])


func _rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_lights.clear()
	for i: int in _service.pieces.size():
		var entry: Dictionary = _service.pieces[i]
		var def: BuildPiece = _service.piece(BuildingService.id_of(entry))
		if def != null:
			add_child(_make(i, def, entry))
	_light_wait = 0.0


func _make(index: int, def: BuildPiece, entry: Dictionary) -> Node3D:
	var node: Node3D = null
	match def.kind:
		BuildPiece.Kind.COVER:
			node = _cover(index, entry)
		BuildPiece.Kind.BRIDGE:
			node = _bridge(index, entry)
		_:
			node = _standing(index, def)
	node.position = entry["pos"]
	node.rotation.y = entry["yaw"]
	node.set_meta(&"building_index", index)
	return node


# A lamp or a piece of decor: E takes it down.
func _standing(index: int, def: BuildPiece) -> Node3D:
	var body: Interactable = Interactable.new()
	body.prompt = "Press E to take down the %s" % def.title.to_lower()
	body.add_child(PropKit.build(def.prop))
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cylinder: CylinderShape3D = CylinderShape3D.new()
	cylinder.radius = def.footprint
	cylinder.height = def.height
	shape.shape = cylinder
	shape.position.y = def.height * 0.5
	body.add_child(shape)
	body.interacted.connect(_service.request_remove.bind(index))
	var radius: float = _service.light_radius(def.id)
	if radius > 0.0:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.light_color = _service.config.lamp_color
		lamp.omni_range = maxf(_service.config.lamp_range, radius * 1.2)
		lamp.position.y = 2.85 if def.kind == BuildPiece.Kind.LAMP else 0.8
		lamp.shadow_enabled = false
		body.add_child(lamp)
		_lights.append(lamp)
	return body


# A plank cover: solid while shut, tipped up (and walk-through) while open.
func _cover(index: int, entry: Dictionary) -> Node3D:
	var size: float = _service.config.cover_size
	var open: bool = entry["open"]
	var body: Interactable = Interactable.new()
	body.prompt = "Press E to %s the hole cover   X: take it down" % ("close" if open else "open")
	var lid: Node3D = PropKit.hole_cover(body, size)
	lid.rotation.x = -PI * 0.5 if open else 0.0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(size, 0.16, size)
	shape.shape = box
	shape.position.y = 0.08
	body.add_child(shape)
	body.interacted.connect(_service.request_toggle.bind(index))
	if open:  # still answers E (over the hole and on the raised planks), but you can climb down through it
		var raised: CollisionShape3D = CollisionShape3D.new()
		var planks: BoxShape3D = BoxShape3D.new()
		planks.size = Vector3(size, size, RAISED_REACH)
		raised.shape = planks
		raised.position = Vector3(0.0, size * 0.5, (RAISED_REACH - size) * 0.5)
		body.add_child(raised)
		body.ready.connect(func() -> void: body.collision_layer = PhysicsLayers.INTERACTABLE)
	return body


# A plank bridge with rope rails from the deck out to the rim.
func _bridge(_index: int, entry: Dictionary) -> Node3D:
	var length: float = entry["length"]
	var width: float = _service.config.bridge_width
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	body.set_meta(&"step_sound", &"step_wood")  # Footsteps
	PropKit.bridge(body, length, width)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(width, 0.2, length)
	shape.shape = box
	shape.position = Vector3(0.0, -0.1, length * 0.5)
	body.add_child(shape)
	for side: float in [-1.0, 1.0]:  # rails keep you on it
		var rail: CollisionShape3D = CollisionShape3D.new()
		var rail_box: BoxShape3D = BoxShape3D.new()
		rail_box.size = Vector3(0.1, 1.0, length)
		rail.shape = rail_box
		rail.position = Vector3(side * width * 0.5, 0.5, length * 0.5)
		body.add_child(rail)
	return body
