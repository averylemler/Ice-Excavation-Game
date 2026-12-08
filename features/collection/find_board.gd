class_name FindBoard
extends Node3D
## The board at camp that shows every find the team has freed, as a small
## copy of its model, with "?" in the slots still to find. A freed find rises
## out of the ice and flies onto the board (fly_in).
## READ-ONLY view: listens to CollectionService; changes no game state.

const BOARD_COLOR: Color = Color(0.45, 0.31, 0.19)
const SLOT_COLOR: Color = Color(0.2, 0.14, 0.09)

## Front face of the slot tiles (the board's front face is at z = 0).
const TILE_FRONT: float = 0.01
## Slot centres stand this far in front of the board.
const SLOT_OUT: float = 0.2
## Size of a shown model, as a share of the slot.
const MODEL_FIT: float = 0.6
## Each slot's shelf: top this far below the slot centre (share of the slot),
## sticking out this far from the board, this thick (metres).
const SHELF_DROP: float = 0.36
const SHELF_DEPTH: float = 0.3
const SHELF_THICK: float = 0.03

var _collection: CollectionService = null
var _config: CollectionConfig = null
var _slots: Dictionary[StringName, Node3D] = {}
var _flying: Dictionary[StringName, int] = {}
var _title: Label3D = Label3D.new()


## Builds the board for every kind of find and follows the collection.
func bind(collection: CollectionService) -> void:
	_collection = collection
	_config = collection.config
	_build()
	collection.collected.connect(func(def: SpecimenDefinition, _first: bool, _loaded: bool) -> void:
		_refresh(def.id))
	collection.reset.connect(_refresh_all)
	_refresh_all()


func _refresh_all() -> void:
	for def: SpecimenDefinition in _collection.all_definitions():
		_refresh(def.id)


## A freed find leaves the ice: a copy rises, spins and flies to its slot,
## and the find itself is hidden (Specimen.take_out_of_ice).
func fly_in(find: Specimen) -> void:
	var def: SpecimenDefinition = find.definition
	var slot: Node3D = _slots.get(def.id) as Node3D
	find.take_out_of_ice()
	if slot == null:
		return
	_flying[def.id] = _flying_count(def.id) + 1
	var flyer: Node3D = display_model(def, 0.0)
	flyer.top_level = true  # moves in world space, not with the board
	add_child(flyer)
	flyer.global_transform = find.global_transform
	var start: Vector3 = flyer.global_position
	var top: Vector3 = start + Vector3.UP * _config.rise_height
	var end_scale: float = _fit_scale(flyer, _config.slot_size * MODEL_FIT)
	var tween: Tween = flyer.create_tween()
	tween.tween_property(flyer, "global_position", top, _config.rise_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(t: float) -> void:
		var target: Vector3 = slot.global_position
		var mid: Vector3 = (top + target) * 0.5 + Vector3.UP * 3.0
		flyer.global_position = top.lerp(mid, t).lerp(mid.lerp(target, t), t)  # a curved arc
		flyer.scale = Vector3.ONE * lerpf(1.0, end_scale, t)
		flyer.rotation.y = TAU * _config.spin_turns * t, 0.0, 1.0, _config.fly_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		flyer.queue_free()
		_flying[def.id] = _flying_count(def.id) - 1
		_refresh(def.id))


## A display copy of a find's model (no gameplay parts), scaled to fit in a
## cube of `fit` metres (0 = full size), centred on its own origin.
static func display_model(def: SpecimenDefinition, fit: float) -> Node3D:
	var model: Node3D = def.scene.instantiate() as Node3D
	model.set_script(null)  # just the looks, not a Specimen
	SpecimenSurface.apply(model)
	if fit > 0.0:
		model.scale = Vector3.ONE * _fit_scale(model, fit)
	return model


## Number of slots showing a find (for tests and the debug panel).
func shown_count() -> int:
	var n: int = 0
	for id: StringName in _slots:
		if _slots[id].has_node("Model"):
			n += 1
	return n


func _refresh(id: StringName) -> void:
	var slot: Node3D = _slots.get(id) as Node3D
	if slot == null:
		return
	var show: bool = _collection.has_found(id) and _flying_count(id) <= 0
	var unknown: Label3D = slot.get_node("Unknown") as Label3D
	unknown.visible = not show
	var label: Label3D = slot.get_node("Name") as Label3D
	label.visible = show
	if show and not slot.has_node("Model"):
		var def: SpecimenDefinition = null
		for d: SpecimenDefinition in _collection.all_definitions():
			if d.id == id:
				def = d
		var s: float = _config.slot_size
		var model: Node3D = display_model(def, s * MODEL_FIT)
		model.name = "Model"
		slot.add_child(model)
		# Stands on its slot's shelf, not floating in front of the tile.
		var bounds: AABB = _visual_bounds(model)
		model.position = Vector3(-bounds.get_center().x, -s * SHELF_DROP - bounds.position.y + SHELF_THICK * 0.5,
				SHELF_DEPTH * 0.5 - SLOT_OUT - bounds.get_center().z)
	elif not show and slot.has_node("Model"):
		var old: Node = slot.get_node("Model")
		slot.remove_child(old)
		old.queue_free()
	_title.text = "KINDS OF FIND  %d / %d" % [_collection.found_count(), _collection.all_definitions().size()]


func _flying_count(id: StringName) -> int:
	return _flying[id] if _flying.has(id) else 0


func _build() -> void:
	var defs: Array[SpecimenDefinition] = _collection.all_definitions()
	var cols: int = maxi(_config.columns, 1)
	var rows: int = ceili(float(defs.size()) / float(cols))
	var s: float = _config.slot_size
	var width: float = cols * s + 0.3
	var height: float = rows * s + 0.55
	_box(Vector3(width, height, 0.06), Vector3(0.0, _config.board_bottom + height * 0.5, -0.03), BOARD_COLOR)
	for x: float in [-width * 0.5 + 0.08, width * 0.5 - 0.08]:  # legs
		_box(Vector3(0.08, _config.board_bottom + 0.1, 0.08), Vector3(x, (_config.board_bottom + 0.1) * 0.5, -0.03), BOARD_COLOR)
	_title.font_size = 64
	_title.pixel_size = 0.003
	_title.outline_size = 8
	_title.position = Vector3(0.0, _config.board_bottom + height - 0.18, 0.01)
	add_child(_title)
	for i: int in defs.size():
		var slot: Node3D = Node3D.new()
		slot.name = String(defs[i].id)
		var col: int = i % cols
		var row: int = i / cols
		slot.position = Vector3((col - (cols - 1) * 0.5) * s, _config.board_bottom + height - 0.45 - row * s, SLOT_OUT)
		add_child(slot)
		# The tile stands 1 cm proud of the board: flush faces z-fought and
		# tore into jagged patches (BUGS B-011).
		_box(Vector3(s * 0.9, s * 0.9, 0.02), Vector3(slot.position.x, slot.position.y, TILE_FRONT - 0.01), SLOT_COLOR)
		_box(Vector3(s * 0.9, SHELF_THICK, SHELF_DEPTH),
				Vector3(slot.position.x, slot.position.y - s * SHELF_DROP, TILE_FRONT + SHELF_DEPTH * 0.5), BOARD_COLOR)
		var unknown: Label3D = Label3D.new()
		unknown.name = "Unknown"
		unknown.text = "?"
		unknown.font_size = 96
		unknown.pixel_size = 0.003
		unknown.position = Vector3(0.0, 0.0, TILE_FRONT + 0.005 - SLOT_OUT)
		unknown.modulate = Color(1, 1, 1, 0.5)
		slot.add_child(unknown)
		var label: Label3D = Label3D.new()
		label.name = "Name"
		label.text = defs[i].display_name
		label.font_size = 28
		label.pixel_size = 0.002
		label.outline_size = 6
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.width = s * 0.9 / label.pixel_size
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.position = Vector3(0.0, s * 0.43, TILE_FRONT + 0.005 - SLOT_OUT)  # name above the model
		slot.add_child(label)
		_slots[defs[i].id] = slot


func _box(size: Vector3, at: Vector3, color: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mesh.material = mat
	mi.mesh = mesh
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # flat panels: no self-shadow acne
	add_child(mi)


# Scale that makes the model's visible size fit in a cube of `fit` metres.
static func _fit_scale(model: Node3D, fit: float) -> float:
	var size: Vector3 = _visual_bounds(model).size / maxf(model.scale.x, 0.0001)
	return fit / maxf(size.x, maxf(size.y, maxf(size.z, 0.01)))


# Offset of the model's visible centre from its origin, in the parent's space.
static func _centre_offset(model: Node3D) -> Vector3:
	return _visual_bounds(model).get_center()


## Box around a model's visible meshes (hidden gameplay stand-ins skipped), in
## the model's parent space (with the model's own scale and rotation).
static func visual_bounds(model: Node3D) -> AABB:
	return _visual_bounds(model)


static func _visual_bounds(model: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var stack: Array[Dictionary] = [{"node": model, "xf": model.transform}]
	while not stack.is_empty():
		var item: Dictionary = stack.pop_back()
		var node: Node = item["node"]
		var xf: Transform3D = item["xf"]
		if node is Node3D and not (node as Node3D).visible:
			continue
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var b: AABB = xf * (node as MeshInstance3D).mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		for child: Node in node.get_children():
			if child is Node3D:
				stack.append({"node": child, "xf": xf * (child as Node3D).transform})
	return box
