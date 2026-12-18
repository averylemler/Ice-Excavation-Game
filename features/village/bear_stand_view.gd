class_name BearStandView
extends Node3D
## The look of the polar bear's ice stand at camp (it replaces the old sell
## crate): a counter with an awning and sign, a price board showing what the
## bear pays per litre for each layer's ice (deeper pays more; layers not
## reached yet show "???"), a stack of ice blocks in the deepest colour sold
## so far, the progress toward the next building, and a "back soon" card
## while the bear is away. Faces +z (the customer side).
## READ-ONLY view: listens to signals; changes no game state.

const WOOD: Color = Color(0.5, 0.33, 0.2)
const AWNING_A: Color = Color(0.2, 0.45, 0.8)
const AWNING_B: Color = Color(0.95, 0.95, 0.95)
const COUNTER: Vector3 = Vector3(1.8, 0.95, 0.6)
## Size of the Tripo stand model (width, awning height, depth).
const MODEL_SIZE: Vector3 = Vector3(2.2, 1.8, 1.4)

var _village: VillageService = null
var _economy: EconomyService = null
var _prices: Label3D = null
var _price_board: MeshInstance3D = null
var _progress: Label3D = null
var _away: Node3D = null
var _blocks_mat: StandardMaterial3D = ShapeKit.mat(Color.WHITE, 0.25)
var _size: Vector3 = COUNTER


## Builds the stand and follows the village, the money price and upgrades.
## `model` (optional) is the Tripo stand, shown instead of the shapes.
func bind(village: VillageService, economy: EconomyService, upgrades: UpgradeService, model: PackedScene = null,
		model_scale: Vector3 = Vector3.ONE) -> void:
	_village = village
	_economy = economy
	_size = MODEL_SIZE * model_scale if model != null else COUNTER
	if model != null:
		var looks: Node3D = model.instantiate() as Node3D
		looks.scale = model_scale
		add_child(looks)
	else:
		_build_shapes()
	_build_signs(model != null)
	village.progress_changed.connect(func(_t: float, _n: float, _loaded: bool) -> void: _refresh())
	village.best_grade_changed.connect(func(_g: int) -> void: _refresh())
	village.reset.connect(_refresh)
	upgrades.stats_changed.connect(_refresh)
	GameSettings.current().changed.connect(_refresh)  # lbs / kg
	_refresh()


## How far behind the stand's centre the bear stands (m, along -z).
func bear_spot() -> float:
	return _size.z * 0.5 - 0.1 if _size != COUNTER else _size.z * 0.5 + 0.4


## Shows or hides the "Gone building, back soon!" card.
func set_bear_away(away: bool) -> void:
	_away.visible = away


func _refresh() -> void:
	var lines: PackedStringArray = PackedStringArray(["THE BEAR PAYS"])
	var base: float = _economy.get_price_per_litre()
	for i: int in _village.layer_count():
		if i <= _village.best_grade + 1:
			lines.append("%s  %s/%s" % [_village.grade_name(i),
					Format.money_cents(IceWeight.price_per_unit(base * _village.layer_value(i))), IceWeight.per_unit_name()])
		else:
			lines.append("???")
	_prices.text = "\n".join(lines)
	UiStyle.fit_board(_prices, _price_board)  # more layers known: the board grows
	if _village.is_complete():
		_progress.text = "Bearville is finished!"
	else:
		var kind: String = String(_village.kind_of(_village.buildings.size())).replace("_", " ")
		_progress.text = "Next %s: %s of ice" % [kind, IceWeight.of(_village.toward, _village.needed())]
		if _village.waits_for_deeper_ice():
			_progress.text = "Next %s: the bear needs %s to finish it" % [kind, _village.grade_name(_village.grade_needed())]
	_blocks_mat.albedo_color = _village.grade_color(maxi(_village.best_grade, 0))


# The placeholder counter, awning and stack of ice blocks.
func _build_shapes() -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.85)
	ShapeKit.box(self, COUNTER, wood, Vector3(0.0, COUNTER.y * 0.5, 0.0))
	ShapeKit.box(self, Vector3(COUNTER.x + 0.1, 0.06, COUNTER.z + 0.1), ShapeKit.mat(WOOD.darkened(0.3), 0.8),
			Vector3(0.0, COUNTER.y + 0.03, 0.0))
	for i: int in 6:  # striped awning
		var color: Color = AWNING_A if i % 2 == 0 else AWNING_B
		var stripe: MeshInstance3D = ShapeKit.box(self, Vector3(COUNTER.x / 6.0, 0.04, 1.1), ShapeKit.mat(color, 0.9),
				Vector3(-COUNTER.x * 0.5 + (i + 0.5) * COUNTER.x / 6.0, 2.3, 0.1))
		stripe.rotation.x = 0.25
	var sold: Label3D = ShapeKit.label(self, "We buy ice! Press E", 32, Vector3(0.0, 0.6, COUNTER.z * 0.5 + 0.01))
	UiStyle.shrink_to_fit(sold, Vector2(COUNTER.x - 0.1, COUNTER.y - 0.1))


# Name sign on two posts behind the stand, price board, progress line,
# ice blocks in the best colour, and the "Gone building" card.
func _build_signs(has_model: bool) -> void:
	var wood: StandardMaterial3D = ShapeKit.mat(WOOD, 0.85)
	var back: float = -_size.z * 0.5 + (0.05 if not has_model else -0.15)
	var sign_y: float = 2.7 if not has_model else _size.y + 0.6
	for x: float in [-_size.x * 0.5 + 0.05, _size.x * 0.5 - 0.05]:
		ShapeKit.box(self, Vector3(0.08, sign_y, 0.08), wood, Vector3(x, sign_y * 0.5, back))
	var name_board: MeshInstance3D = ShapeKit.box(self, Vector3(_size.x + 0.2, 0.42, 0.06), wood, Vector3(0.0, sign_y, back))
	ShapeKit.board_label(self, name_board, "POLAR BEAR ICE CO." if not has_model else "POLAR BEAR ICE CO. - WE BUY ICE!",
			56 if not has_model else 46)
	_progress = ShapeKit.label(self, "", 30, Vector3(0.0, sign_y + 0.35, back))
	_progress.modulate = Color(0.8, 0.95, 1.0)
	# Price board on its own post, to the customer's left.
	var px: float = -_size.x * 0.5 - 0.65
	ShapeKit.box(self, Vector3(0.08, 1.6, 0.08), wood, Vector3(px, 0.8, 0.1))
	_price_board = ShapeKit.box(self, Vector3(1.05, 1.05, 0.05), ShapeKit.mat(Color(0.12, 0.16, 0.2), 0.9), Vector3(px, 1.75, 0.12))
	_prices = ShapeKit.label(self, "", 22, Vector3(px, 1.75, 0.16), 0.0035)
	# A stack of ice blocks beside the stand, in the best ice sold so far.
	for i: int in 5:
		var at: Vector3 = Vector3(_size.x * 0.5 + 0.35, 0.15 if i < 3 else 0.45, -0.25 + (i % 3) * 0.3)
		if i >= 3:
			at.z = -0.1 + (i - 3) * 0.3
		ShapeKit.box(self, Vector3(0.38, 0.28, 0.28), _blocks_mat, at)
	_away = Node3D.new()
	add_child(_away)
	var card_at: Vector3 = Vector3(0.0, 1.3, -0.2) if not has_model else Vector3(0.0, _size.y * 0.62, _size.z * 0.5 + 0.06)
	var card_board: MeshInstance3D = ShapeKit.box(_away, Vector3(0.9, 0.4, 0.03), ShapeKit.mat(Color(0.95, 0.9, 0.75), 0.9), card_at)
	var card: Label3D = ShapeKit.board_label(_away, card_board, "Gone building!\nBack soon", 28)
	card.modulate = Color(0.25, 0.15, 0.1)
	card.outline_size = 0
	_away.visible = false
