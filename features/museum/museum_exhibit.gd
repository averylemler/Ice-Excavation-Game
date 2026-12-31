class_name MuseumExhibit
extends Node3D
## One exhibit in the walk-in museum: its stand (a podium, a large stand or a
## giant plinth; table finds share a table the building puts up), the find's
## model once it has been found ("?" until then), and a label with its name,
## when and on which expedition it was first found, and its best quality.
## Origin = where the model's bottom centre stands (top of the stand).
## READ-ONLY view: shows a CollectionService record; changes no game state.

const MONTHS: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

## The find this exhibit is for.
var definition: SpecimenDefinition = null
## MuseumLayout.Kind of stand.
var kind: int = MuseumLayout.Kind.PODIUM

var _config: MuseumConfig = null
var _model: Node3D = null
var _unknown: Label3D = Label3D.new()
var _label: Label3D = Label3D.new()
var _glass: Node3D = null
var _barrier: StaticBody3D = null  # a shown giant is solid
var _turn: float = 0.0
var _shown: Vector3 = Vector3.ONE  # room the model takes (m)
var _stand: Vector3 = Vector3.ONE  # length, height, depth
var _letter_size: float = 0.0022


## Builds the stand (from `stands`) and label for `def` (call once, before
## adding to the tree).
## `size` = length, height and depth of a giant's stand, `turn` = how far its
## model is turned on it (rotation.y).
func setup(config: MuseumConfig, def: SpecimenDefinition, p_kind: int, stands: MuseumStands, size: Vector3, turn: float) -> void:
	_config = config
	definition = def
	kind = p_kind
	_turn = turn
	_shown = GiantRows.shown(config, def) if kind == MuseumLayout.Kind.GIANT else Vector3.ONE * MuseumLayout.fit_of(config, kind)
	match kind:
		MuseumLayout.Kind.PODIUM: _stand = MuseumStands.square(config.podium_size)
		MuseumLayout.Kind.LARGE: _stand = MuseumStands.square(config.large_size)
		_: _stand = size
	name = String(def.id)
	_build_stand(stands)
	var fit: float = MuseumLayout.fit_of(config, kind)
	_unknown.text = "?"
	_unknown.font_size = 160 if kind == MuseumLayout.Kind.GIANT else 96
	_unknown.pixel_size = fit * 0.006
	_unknown.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_unknown.modulate = Color(1, 1, 1, 0.45)
	_unknown.position = Vector3(0.0, fit * 0.45, 0.0)
	UiStyle.sign_text(_unknown, true, Color(1, 1, 1, 0.45))
	_unknown.outline_size = 0
	add_child(_unknown)
	_label.font_size = 40 if kind == MuseumLayout.Kind.GIANT else 28
	_label.pixel_size = 0.0035 if kind == MuseumLayout.Kind.GIANT else (0.0017 if kind == MuseumLayout.Kind.TABLE else 0.0022)
	_letter_size = _label.pixel_size
	_label.outline_size = 8
	if kind == MuseumLayout.Kind.TABLE:
		_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	elif kind != MuseumLayout.Kind.PODIUM:
		_label.rotation.x = -MuseumStands.PLAQUE_LEAN  # lies on the plaque
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.position = _label_spot()
	UiStyle.sign_text(_label, false, UiStyle.config().cream)
	add_child(_label)
	show_record({})


## Puts a glass case over the find (Glass Display Cases), or takes it off.
## Giant finds stand in their own hall without one.
func set_glass(on: bool) -> void:
	if kind == MuseumLayout.Kind.GIANT:
		return
	if on and _glass == null:
		_glass = _build_glass()
		add_child(_glass)
	elif not on and _glass != null:
		_glass.queue_free()
		_glass = null


## True while the find is under glass (tests).
func has_glass() -> bool:
	return _glass != null


## Shows a collection record ({} = not found yet): the model and the label text.
func show_record(record: Dictionary) -> void:
	var found: bool = not record.is_empty()
	_unknown.visible = not found
	if found and _model == null:
		_model = FindModels.display_model(definition, fit())
		_model.name = "Model"
		_model.rotation.y += _turn
		add_child(_model)
		FindModels.stand_on(_model, Vector3.ZERO)
		if kind == MuseumLayout.Kind.GIANT:
			_barrier = _solid(_shown * 0.85, Vector3(0.0, _shown.y * 0.425, 0.0))
			_barrier.rotation.y = _turn
	elif not found and _model != null:
		remove_child(_model)
		_model.queue_free()
		_model = null
		if _barrier != null:
			_barrier.queue_free()
			_barrier = null
	_label.text = label_text(definition, record)
	_fit_label()


## Longest side (m) the find is shown at.
func fit() -> float:
	return maxf(_shown.x, maxf(_shown.y, _shown.z))


## True while the find's model is on show.
func is_shown() -> bool:
	return _model != null


## The label's text for a find and its record ({} = not found yet).
static func label_text(def: SpecimenDefinition, record: Dictionary) -> String:
	if record.is_empty():
		return "???\nNot found yet"
	var best: float = record.get("best_condition", 0.0)
	var lines: PackedStringArray = PackedStringArray([def.display_name])
	var when: int = record.get("first_found", 0)
	lines.append("Found %s" % date_text(when) if when > 0 else "Found before records began")
	var expedition: int = record.get("expedition", 0)
	if expedition > 0:
		lines.append("Expedition %d" % expedition)
	var times: int = record.get("times", 1)
	lines.append("Quality %.0f %% (%s)%s" % [best, quality_word(best), "  x%d" % times if times > 1 else ""])
	return "\n".join(lines)


## "Dec 9, 2026" for a unix time (local time of this PC).
static func date_text(unix: int) -> String:
	var bias_minutes: int = Time.get_time_zone_from_system().get("bias", 0)
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix + bias_minutes * 60)
	var month: int = d["month"]
	var day: int = d["day"]
	var year: int = d["year"]
	return "%s %d, %d" % [MONTHS[clampi(month - 1, 0, 11)], day, year]


## A word for a condition %: Pristine, Fine, Good, Worn or Damaged.
static func quality_word(condition: float) -> String:
	if condition >= 97.0:
		return "Pristine"
	if condition >= 85.0:
		return "Fine"
	if condition >= 65.0:
		return "Good"
	return "Worn" if condition >= 40.0 else "Damaged"


# Long names get smaller letters, so the text stays on its plaque or panel.
func _fit_label() -> void:
	var room: float = INF
	match kind:
		MuseumLayout.Kind.PODIUM: room = _config.podium_size.x - 0.28
		MuseumLayout.Kind.LARGE: room = MuseumStands.LARGE_PLAQUE.x - 0.1
		MuseumLayout.Kind.GIANT: room = MuseumStands.GIANT_PLAQUE.x - 0.16
	_label.pixel_size = _letter_size
	var wide: float = UiStyle.text_size_3d(_label).x
	if wide > room:
		_label.pixel_size *= room / wide


func _label_spot() -> Vector3:
	var fit: float = MuseumLayout.fit_of(_config, kind)
	match kind:
		MuseumLayout.Kind.TABLE:
			return Vector3(0.0, fit + 0.2, 0.0)  # above the find (tables stand close together)
		MuseumLayout.Kind.PODIUM:
			return Vector3(0.0, -0.2, _config.podium_size.x * 0.5 - 0.03)  # on the podium's dark panel
		MuseumLayout.Kind.LARGE:
			return MuseumStands.plaque_top(_stand, MuseumStands.LARGE_PLAQUE)
	return MuseumStands.plaque_top(_stand, MuseumStands.GIANT_PLAQUE)


# The stand under the find (origin = its top centre), solid for players.
# Table finds share a table that the building puts up.
func _build_stand(stands: MuseumStands) -> void:
	if kind == MuseumLayout.Kind.TABLE:
		return
	stands.show(self, kind, _stand)
	_solid(_stand, Vector3(0.0, -_stand.y * 0.5, 0.0))


func _solid(size: Vector3, at: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	add_child(body)
	return body


# A clear box with a thin brass frame, just bigger than the find's fit.
func _build_glass() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "GlassCase"
	var fit: float = MuseumLayout.fit_of(_config, kind)
	var w: float = fit + _config.glass_margin * 2.0
	var h: float = fit + _config.glass_margin
	var glass: StandardMaterial3D = ShapeKit.mat(Color(0.8, 0.92, 1.0), 0.02)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.16
	glass.metallic_specular = 1.0
	ShapeKit.box(root, Vector3(w, h, w), glass, Vector3(0.0, h * 0.5, 0.0))
	var brass: StandardMaterial3D = ShapeKit.mat(Color(0.85, 0.68, 0.3), 0.3)
	for x: float in [-w * 0.5, w * 0.5]:
		for z: float in [-w * 0.5, w * 0.5]:
			ShapeKit.box(root, Vector3(0.025, h, 0.025), brass, Vector3(x, h * 0.5, z))
	ShapeKit.box(root, Vector3(w + 0.02, 0.03, w + 0.02), brass, Vector3(0.0, h, 0.0))
	return root
