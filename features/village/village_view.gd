class_name VillageView
extends Node3D
## Shows Bearville from VillageService: one VillageBuilding per
## building in its ice colour, the zipline from the camp deck, the village
## sign, and the polar bear, who rides over to build each new building
## (BearTrip). Buildings from a save or a join appear finished at once.
## READ-ONLY view: listens to VillageService; changes no game state.

## Emitted when the bear leaves its stand to build, and when it is back.
signal bear_left()
signal bear_returned()

const POLE_COLOR: Color = Color(0.42, 0.29, 0.18)
const ROPE_COLOR: Color = Color(0.25, 0.22, 0.2)
const ROPE_SEGMENTS: int = 16

var bear: PolarBear = PolarBear.new()

var _service: VillageService = null
var _config: VillageConfig = null
var _pit_config: PitConfig = null
var _layout: VillageLayout = null
var _buildings: Array[VillageBuilding] = []
var _pending: Array[int] = []
var _trip: BearTrip = null
var _zipline: Node3D = null
var _sign: Node3D = null
var _home: Vector3 = Vector3.ZERO
var _home_facing: float = 0.0


## Follows the service. The bear waits behind the stand at `home` (world),
## facing `facing` (radians). Called once by VillageSite.
func bind(service: VillageService, pit_config: PitConfig, home: Vector3, facing: float) -> void:
	_service = service
	_config = service.config
	_pit_config = pit_config
	_home = home
	_home_facing = facing
	bear.name = "PolarBear"
	bear.model = _config.bear_model
	bear.model_scale = _config.bear_model_scale
	add_child(bear)
	_send_bear_home()
	place()
	service.building_added.connect(_on_building_added)
	service.reset.connect(_clear)


## (Re)places the zipline, sign and every building for the current pit size
## (the rim moves with it). Called when a pit is built.
func place() -> void:
	_layout = VillageLayout.new(_config, _pit_config)
	if _zipline != null:
		_zipline.queue_free()
	_zipline = _build_zipline()
	if _sign != null:
		_sign.queue_free()
	_sign = _build_sign()
	for i: int in _buildings.size():
		_buildings[i].position = _layout.plot(i)
		_buildings[i].rotation.y = _layout.plot_facing(i)
	if _trip != null:
		finish_all()  # paths changed; don't let the bear walk the old ones


## Builds every waiting building at once and sends the bear home (cheat,
## pit size change).
func finish_all() -> void:
	if _trip != null:
		_trip.cancel()
		_trip = null
	for b: VillageBuilding in _buildings:
		b.set_progress(1.0)
	_pending.clear()
	_send_bear_home()
	bear_returned.emit()


## The village layout in use (debug teleport, tests).
func layout() -> VillageLayout:
	return _layout


## Buildings shown, finished or not (tests, debug).
func building_nodes() -> Array[VillageBuilding]:
	return _buildings


## True while the bear is away building.
func is_bear_away() -> bool:
	return _trip != null


## Lines for the debug overlay (added to the village panel).
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["bear %s, %d building(s) waiting, bear at %s" % [
		"away" if _trip != null else "at the stand", _pending.size(), bear.global_position.snapped(Vector3.ONE * 0.1)]])


func _on_building_added(index: int, grade: int, loaded: bool) -> void:
	var b: VillageBuilding = VillageBuilding.new()
	b.name = "Building%d" % index
	add_child(b)
	var glow: float = _config.glow_energy if grade >= _config.glow_from_layer else 0.0
	b.setup(_service.kind_of(index), grade, _service.grade_color(grade), glow)
	b.position = _layout.plot(index)
	b.rotation.y = _layout.plot_facing(index)
	if _config.family_every > 0 and _is_family_home(index):
		b.add_family(index, _config.bear_model, _config.bear_model_scale)
	_buildings.append(b)
	if loaded:
		b.set_progress(1.0)
		return
	b.set_progress(0.0)
	_pending.append(index)
	if _trip == null:
		_next_trip()


# Every Nth home gets a bear family.
func _is_family_home(index: int) -> bool:
	if not _service.kind_of(index) in VillageBuildings.HOMES:
		return false
	var homes: int = 0
	for i: int in index + 1:
		if _service.kind_of(i) in VillageBuildings.HOMES:
			homes += 1
	return homes % _config.family_every == 0


func _next_trip() -> void:
	while not _pending.is_empty():
		var index: int = _pending.pop_front()
		if index >= _buildings.size():
			continue
		var building: VillageBuilding = _buildings[index]
		_trip = BearTrip.new(bear, _layout, _config)
		var trip: BearTrip = _trip
		bear_left.emit()
		var finished: bool = await trip.run(index, building, _service.grade_color(building.grade), _home, _home_facing)
		if not finished or trip != _trip:
			return  # cancelled: finish_all() or _clear() already tidied up
		_trip = null
	_send_bear_home()
	bear_returned.emit()


func _clear() -> void:
	if _trip != null:
		_trip.cancel()
		_trip = null
	_pending.clear()
	for b: VillageBuilding in _buildings:
		b.queue_free()
	_buildings.clear()
	_send_bear_home()
	bear_returned.emit()


func _send_bear_home() -> void:
	if not bear.is_inside_tree():
		return
	bear.global_position = _home
	bear.rotation.y = _home_facing
	bear.pose = PolarBear.Pose.STAND
	bear.carry(Color.WHITE, false)


func _build_zipline() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Zipline"
	add_child(root)
	var wood: StandardMaterial3D = ShapeKit.mat(POLE_COLOR, 0.9)
	var rope: StandardMaterial3D = ShapeKit.mat(ROPE_COLOR, 0.9)
	var deck_top: Vector3 = _layout.deck_pole_top()
	var village_top: Vector3 = _layout.village_pole_top()
	for top: Vector3 in [deck_top, village_top]:
		var bottom: float = _pit_config.deck_height if top == deck_top else 0.0
		ShapeKit.stick(root, Vector3(top.x, bottom, top.z), top + Vector3.UP * 0.25, 0.09, wood)
		ShapeKit.sphere(root, Vector3(0.22, 0.22, 0.22), rope, top)  # pulley
		for rung: int in int((top.y - bottom) / 0.45):  # pegs the bear climbs
			var y: float = bottom + 0.3 + rung * 0.45
			ShapeKit.stick(root, Vector3(top.x - 0.18, y, top.z), Vector3(top.x + 0.18, y, top.z), 0.025, wood)
	var last: Vector3 = _layout.rope_point(0.0)
	for i: int in range(1, ROPE_SEGMENTS + 1):
		var p: Vector3 = _layout.rope_point(float(i) / ROPE_SEGMENTS)
		ShapeKit.stick(root, last, p, 0.02, rope)
		last = p
	return root


func _build_sign() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "VillageSign"
	add_child(root)
	var pole: Vector3 = _layout.village_pole_top()
	var dir: Vector3 = Vector3(pole.x, 0.0, pole.z).normalized()
	root.position = Vector3(pole.x, 0.0, pole.z) + dir.cross(Vector3.UP) * 1.6
	root.rotation.y = atan2(-dir.x, -dir.z)  # faces back toward the camp
	var wood: StandardMaterial3D = ShapeKit.mat(POLE_COLOR, 0.9)
	ShapeKit.box(root, Vector3(0.1, 2.0, 0.1), wood, Vector3(0.0, 1.0, 0.0))
	ShapeKit.box(root, Vector3(1.9, 0.6, 0.08), wood, Vector3(0.0, 1.8, 0.0))
	ShapeKit.label(root, "BEARVILLE", 72, Vector3(0.0, 1.8, 0.05))
	return root
