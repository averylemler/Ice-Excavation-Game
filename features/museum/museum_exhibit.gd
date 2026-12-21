class_name MuseumExhibit
extends Node3D
## One exhibit in the walk-in museum: its stand (a podium, a large stand or a
## giant plinth; table finds share a table the building puts up), the find's
## model once it has been found ("?" until then), and a label with its name,
## when and on which expedition it was first found, and its best quality.
## Origin = where the model's bottom centre stands (top of the stand).
## READ-ONLY view: shows a CollectionService record; changes no game state.

const STAND: Color = Color(0.9, 0.9, 0.92)
const STAND_TRIM: Color = Color(0.35, 0.42, 0.55)
const PLAQUE: Color = Color(0.2, 0.16, 0.12)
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


## Builds the stand and label for `def` (call once, before adding to the tree).
func setup(config: MuseumConfig, def: SpecimenDefinition, p_kind: int) -> void:
	_config = config
	definition = def
	kind = p_kind
	name = String(def.id)
	_build_stand()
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
	_label.outline_size = 8
	_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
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
		_model = FindModels.display_model(definition, MuseumLayout.fit_of(_config, kind))
		_model.name = "Model"
		add_child(_model)
		FindModels.stand_on(_model, Vector3.ZERO)
	elif not found and _model != null:
		remove_child(_model)
		_model.queue_free()
		_model = null
	_label.text = label_text(definition, record)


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


func _label_spot() -> Vector3:
	var fit: float = MuseumLayout.fit_of(_config, kind)
	match kind:
		MuseumLayout.Kind.TABLE:
			return Vector3(0.0, fit + 0.2, 0.0)  # above the find (tables stand close together)
		MuseumLayout.Kind.PODIUM:
			return Vector3(0.0, -0.12, _config.podium_size.x * 0.5 + 0.03)  # on the podium's front
		MuseumLayout.Kind.LARGE:
			return Vector3(0.0, 0.3, _config.large_size.x * 0.5 + 0.7)  # in front of its plaque
	return Vector3(0.0, 0.7, _config.giant_size.x * 0.5 + 1.0)


# The stand under the find (origin = its top centre), solid for players.
func _build_stand() -> void:
	match kind:
		MuseumLayout.Kind.PODIUM:
			var s: Vector2 = _config.podium_size
			ShapeKit.box(self, Vector3(s.x, s.y, s.x), ShapeKit.mat(STAND, 0.6), Vector3(0.0, -s.y * 0.5, 0.0))
			ShapeKit.box(self, Vector3(s.x + 0.12, 0.08, s.x + 0.12), ShapeKit.mat(STAND_TRIM, 0.7),
					Vector3(0.0, -s.y + 0.04, 0.0))
			_solid(Vector3(s.x, s.y, s.x), Vector3(0.0, -s.y * 0.5, 0.0))
		MuseumLayout.Kind.LARGE:
			var s: Vector2 = _config.large_size
			ShapeKit.box(self, Vector3(s.x, s.y, s.x), ShapeKit.mat(STAND_TRIM, 0.7), Vector3(0.0, -s.y * 0.5, 0.0))
			_plaque(Vector3(0.0, -s.y, s.x * 0.5 + 0.4), Vector3(0.9, 0.55, 0.1))
			_solid(Vector3(s.x, s.y, s.x), Vector3(0.0, -s.y * 0.5, 0.0))
		MuseumLayout.Kind.GIANT:
			var s: Vector2 = _config.giant_size
			ShapeKit.box(self, Vector3(s.x, s.y, s.x), ShapeKit.mat(STAND, 0.5), Vector3(0.0, -s.y * 0.5, 0.0))
			ShapeKit.box(self, Vector3(s.x + 0.6, 0.2, s.x + 0.6), ShapeKit.mat(STAND_TRIM, 0.6),
					Vector3(0.0, -s.y + 0.1, 0.0))
			_plaque(Vector3(0.0, -s.y, s.x * 0.5 + 0.6), Vector3(1.6, 0.9, 0.12))
			_solid(Vector3(s.x, s.y, s.x), Vector3(0.0, -s.y * 0.5, 0.0))


# A dark stand-up plaque in front of a big stand (the label floats on it).
func _plaque(base: Vector3, size: Vector3) -> void:
	var plaque: MeshInstance3D = ShapeKit.box(self, size, ShapeKit.mat(PLAQUE, 0.8), base + Vector3.UP * size.y * 0.5)
	plaque.rotation.x = -0.35


func _solid(size: Vector3, at: Vector3) -> void:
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
