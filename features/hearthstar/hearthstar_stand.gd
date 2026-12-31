class_name HearthstarStand
extends Node3D
## The Hearthstar's place in the owl's museum (Avery: "every time you find a
## piece, it goes into the museum; once the Hearthstar is complete, it lights
## up"): a round dais with a brass star frame that fills up piece by piece, a
## plaque that counts them, and light and rays once the star is whole.
## Origin on the floor, facing +z.
## READ-ONLY view of HearthstarService; changes no game state.

const DAIS: float = 1.9
const POST: float = 0.42
## Size of the bright heart of the whole star (m).
const CORE: float = 0.5

var _config: HearthstarConfig = null
var _service: HearthstarService = null
var _star: Node3D = Node3D.new()
var _pieces: Dictionary[int, MeshInstance3D] = {}
var _rays: MeshInstance3D = null
var _core: MeshInstance3D = null
var _light: OmniLight3D = OmniLight3D.new()
var _plaque: Label3D = null
var _lit: float = 0.0  # 0 = broken, 1 = whole and shining
var _tween: Tween = null


## Builds the stand out of `ice` (a mesh for the dais and its post) and
## follows `service`. `sign_board` = the plaque's material.
func setup(service: HearthstarService, ice: Mesh, sign_board: Material) -> void:
	name = "Hearthstar"
	_service = service
	_config = service.config
	var base: MeshInstance3D = MeshInstance3D.new()
	base.mesh = ice
	add_child(base)
	_star.position.y = _config.height
	add_child(_star)
	HearthstarModel.frame(_star, _config)
	_core = ShapeKit.sphere(_star, Vector3.ONE * CORE, ShapeKit.mat(_config.light_color, 0.4, 2.0), Vector3(0.0, 0.0, 0.16))
	_rays = HearthstarModel.rays(_config)
	_rays.position.z = -0.35
	_star.add_child(_rays)
	_light.position = Vector3(0.0, 0.0, 1.1)
	_light.light_color = _config.light_color
	_light.omni_range = _config.light_reach
	_star.add_child(_light)
	var place: Node3D = Node3D.new()
	place.position = Vector3(0.0, 0.78, 1.0)
	place.rotation.x = -0.35
	add_child(place)
	var board: MeshInstance3D = ShapeKit.box(place, Vector3(1.9, 0.78, 0.06), sign_board, Vector3.ZERO)
	_plaque = ShapeKit.label(place, "", 40, Vector3(0.0, 0.0, 0.04), 0.0034)
	_plaque.width = 1.75 / _plaque.pixel_size
	_plaque.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.sign_text(_plaque, false, UiStyle.config().cream)
	board.name = "Board"
	_solid(DAIS, 0.16, 0.08)
	_solid(POST, 1.4, 0.7)
	service.piece_taken.connect(_on_piece_taken)
	_on_piece_taken(-1)


## The mesh for the dais and post, drawn by `turned` (profile, foot).
static func base_profiles() -> Array[PackedVector2Array]:
	return [PackedVector2Array([Vector2(DAIS, 0.0), Vector2(DAIS, 0.1), Vector2(DAIS - 0.06, 0.16), Vector2(0.0, 0.16)]),
		PackedVector2Array([Vector2(0.75, 0.16), Vector2(0.75, 0.28), Vector2(0.5, 0.36), Vector2(POST - 0.06, 0.5),
			Vector2(POST - 0.1, 1.2), Vector2(0.5, 1.36), Vector2(0.55, 1.46), Vector2(0.0, 1.46)])]


## How many pieces are in the frame (tests).
func shown_count() -> int:
	return _pieces.size()


## 0 while pieces are missing .. 1 when the whole star shines (tests).
func lit() -> float:
	return _lit


func _process(delta: float) -> void:
	if _rays.visible:
		_rays.rotation.z -= delta * TAU * _config.ray_turns_per_minute / 60.0


# index = the piece that was just found, -1 = show what is there (load, join).
func _on_piece_taken(index: int) -> void:
	for i: int in _config.count():
		if _service.has_piece(i) and not _pieces.has(i):
			_pieces[i] = HearthstarModel.piece(_config, i, _config.piece_glow)
			_star.add_child(_pieces[i])
		elif not _service.has_piece(i) and _pieces.has(i):
			_pieces[i].queue_free()
			_pieces.erase(i)
	var n: int = _service.found_count()
	var words: String = _config.plaque_whole if _service.is_whole() else (_config.plaque_none if n == 0 else _config.plaque_some % n)
	_plaque.text = "%s\n%s" % [_config.title, words]
	if _tween != null:
		_tween.kill()
	var whole: float = 1.0 if _service.is_whole() else 0.0
	if index < 0 or not is_inside_tree():
		for i: int in _pieces:
			_pieces[i].position = Vector3.ZERO
		_shine(whole)
		return
	_shine(0.0)
	var falling: MeshInstance3D = _pieces[index]
	falling.position = Vector3(0.0, _config.drop, 0.6)
	_tween = create_tween()
	_tween.tween_property(falling, "position", Vector3.ZERO, _config.drop_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if whole > 0.0:
		_tween.tween_method(_shine, 0.0, 1.0, _config.light_up_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


# Sets every light for `amount` of the whole star's shine.
func _shine(amount: float) -> void:
	_lit = amount
	for i: int in _pieces:
		(_pieces[i].material_override as StandardMaterial3D).emission_energy_multiplier = lerpf(_config.piece_glow, _config.whole_glow, amount)
	var share: float = _config.share_when_broken * _pieces.size() / _config.count()
	_light.light_energy = _config.light_energy * lerpf(share, 1.0, amount)
	_core.visible = amount > 0.0
	_core.scale = Vector3.ONE * CORE * maxf(amount, 0.01)
	_rays.visible = amount > 0.0
	_rays.scale = Vector3.ONE * maxf(amount, 0.01)


func _solid(radius: float, height: float, y: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var round: CylinderShape3D = CylinderShape3D.new()
	round.radius = radius
	round.height = height
	shape.shape = round
	body.position.y = y
	body.add_child(shape)
	add_child(body)
