class_name VillageView
extends Node3D
## Shows Bearville from VillageService: one VillageBuilding per
## building in its ice colour, the town pole, the village
## sign, and the polar bear, who walks over to build more of the next
## building every 750 lbs of ice sold (BearTrip), so it rises every few sales. Buildings from
## a save or a join appear at once.
## READ-ONLY view: listens to VillageService; changes no game state.

## Emitted when the bear leaves its stand to build, and when it is back.
signal bear_left()
signal bear_returned()
## There is something to build, but the bear is lent out (lend_bear).
signal bear_wanted()

const POLE_COLOR: Color = Color(0.42, 0.29, 0.18)
const ROPE_COLOR: Color = Color(0.25, 0.22, 0.2)

var bear: PolarBear = PolarBear.new()
## Middle of the town square, its +z turned toward the camp: where upgrade
## props stand in Bearville (an UpgradeLooks anchor). Moves with the town.
var looks_anchor: Node3D = Node3D.new()

## The town's lampposts and recruiting posters (from upgrades).
var decor: VillageDecor = VillageDecor.new()
## Lights the tall buildings' windows after dark.
var night: VillageNight = VillageNight.new()

var _service: VillageService = null
var _config: VillageConfig = null
var _pit_config: PitConfig = null
var _layout: VillageLayout = null
var _buildings: Array[VillageBuilding] = []
var _trip: BearTrip = null
var _pole: Node3D = null
var _sign: Node3D = null
var _home: Vector3 = Vector3.ZERO
var _home_facing: float = 0.0
var _lent: bool = false


## Follows the service. The bear waits behind the stand at `home` (world),
## facing `facing` (radians). Called once by VillageSite.
func bind(service: VillageService, pit_config: PitConfig, home: Vector3, facing: float) -> void:
	_service = service
	_config = service.config
	_pit_config = pit_config
	_home = home
	_home_facing = facing
	bear.name = "PolarBear"
	bear.model_scale = _config.bear_model_scale
	bear.wear(BearSkin.Wear.TRADER)
	add_child(bear)
	decor.name = "Decor"
	add_child(decor)
	night.name = "Night"
	night.follow(_buildings)
	add_child(night)
	_send_bear_home()
	place()
	service.building_added.connect(_on_building_added)
	service.progress_changed.connect(_on_progress_changed)
	service.reset.connect(_clear)


## (Re)places the town pole, sign and every building for the current pit size
## (the rim moves with it). Called when a pit is built.
func place() -> void:
	_layout = VillageLayout.new(_config, _pit_config)
	if looks_anchor.get_parent() == null:
		looks_anchor.name = "LooksAnchor"
		add_child(looks_anchor)
	looks_anchor.position = _layout.centre()
	looks_anchor.rotation.y = atan2(-looks_anchor.position.x, -looks_anchor.position.z)
	if _pole != null:
		_pole.queue_free()
	_pole = _build_pole()
	if _sign != null:
		_sign.queue_free()
	_sign = _build_sign()
	for i: int in _buildings.size():
		_buildings[i].position = _layout.plot(i)
		_buildings[i].rotation.y = _layout.plot_facing(i)
	if _trip != null:
		finish_all()  # paths changed; don't let the bear walk the old ones
	decor.set_town(_layout, _config, _buildings)


## Builds everything paid for at once and sends the bear home (cheat, pit
## size change).
func finish_all() -> void:
	if _trip != null:
		_trip.cancel()
		_trip = null
	for i: int in _buildings.size():
		_buildings[i].set_progress(maxf(_buildings[i].progress, _target(i)))
	_send_bear_home()
	bear_returned.emit()


## Moves where the bear waits behind the stand (the stand moved with the pit size).
func set_home(home: Vector3, facing: float) -> void:
	_home = home
	_home_facing = facing
	if _trip == null:
		_send_bear_home()


## The village layout in use (debug teleport, tests).
func layout() -> VillageLayout:
	return _layout


## Buildings shown, finished or not (tests, debug).
func building_nodes() -> Array[VillageBuilding]:
	return _buildings


## True while the bear is away building.
func is_bear_away() -> bool:
	return _trip != null


## Hands the bear over to someone else to move (GuideBear leading a new
## player), or null if it is away building. Building comes first: give it back
## when bear_wanted is emitted.
func lend_bear() -> PolarBear:
	if _trip != null or _lent:
		return null
	_lent = true
	return bear


## Puts a lent bear back behind its stand; it goes to build what was paid for meanwhile.
func take_back_bear() -> void:
	if not _lent:
		return
	_lent = false
	_send_bear_home()
	_next_trip()


## Where the bear waits, behind the counter (world).
func bear_home() -> Vector3:
	return _home


## Lines for the debug overlay (added to the village panel).
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["bear %s, next job building %d, bear at %s" % [
		"lent to the guide" if _lent else ("away" if _trip != null else "at the stand"), _next_job(), bear.global_position.snapped(Vector3.ONE * 0.1)]])


func _on_building_added(index: int, grade: int, loaded: bool) -> void:
	var b: VillageBuilding = _building(index)
	b.set_ice(grade, _service.grade_color(grade), _glow(grade))
	if loaded:
		b.set_progress(1.0)
	elif _trip == null:
		_next_trip()


# A sale paid for more of the next building: once another trip's worth of
# ice is stored (VillageConfig.trip_lbs), the bear goes to build with it.
func _on_progress_changed(_toward: float, _needed: float, loaded: bool) -> void:
	var index: int = _service.buildings.size()
	if _service.is_complete() or _target(index) <= 0.0:
		return
	var b: VillageBuilding = _building(index)
	var grade: int = maxi(_service.next_grade, 0)
	b.set_ice(grade, _service.grade_color(grade), _glow(grade))
	if loaded:
		b.set_progress(_target(index))
	elif _trip == null:
		_next_trip()


# The building at `index`, made (with nothing built yet) if it isn't shown.
func _building(index: int) -> VillageBuilding:
	while _buildings.size() <= index:
		var i: int = _buildings.size()
		var b: VillageBuilding = VillageBuilding.new()
		b.name = "Building%d" % i
		add_child(b)
		b.setup(_service.kind_of(i), 0, _service.grade_color(0), 0.0)
		b.position = _layout.plot(i)
		b.rotation.y = _layout.plot_facing(i)
		if _config.family_every > 0 and _is_family_home(i):
			b.add_family(i, _config.bear_model_scale)
		b.set_progress(0.0)
		b.finished.connect(decor.refresh)
		_buildings.append(b)
	return _buildings[index]


func _glow(grade: int) -> float:
	return _config.glow_energy if grade >= _config.glow_from_layer else 0.0


# How much of building `index` the bear should have built (0..1): whole
# trips' worth of ice (VillageService.built_fraction).
func _target(index: int) -> float:
	if index < _service.buildings.size():
		return 1.0
	if index > _service.buildings.size():
		return 0.0
	return _service.built_fraction()


# The first building with blocks paid for but not built yet, or -1.
func _next_job() -> int:
	for i: int in _buildings.size():
		var b: VillageBuilding = _buildings[i]
		if b.blocks_at(_target(i)) > b.blocks_shown():
			return i
	return -1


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
	if _next_job() < 0:
		return
	if _lent:
		bear_wanted.emit()  # whoever has it gives it back, and that starts the trip
		return
	while _next_job() >= 0:
		var index: int = _next_job()
		var building: VillageBuilding = _buildings[index]
		_trip = BearTrip.new(bear, _layout, _config)
		var trip: BearTrip = _trip
		bear_left.emit()
		var finished: bool = await trip.run(index, building, _target.bind(index),
				_service.grade_color(building.grade), _home, _home_facing)
		if not finished or trip != _trip:
			return  # cancelled: finish_all() or _clear() already tidied up
		_trip = null
	_send_bear_home()
	bear_returned.emit()


func _clear() -> void:
	if _trip != null:
		_trip.cancel()
		_trip = null
	for b: VillageBuilding in _buildings:
		b.queue_free()
	_buildings.clear()
	decor.refresh()
	_send_bear_home()
	bear_returned.emit()


func _send_bear_home() -> void:
	if _lent or not bear.is_inside_tree():
		return
	bear.global_position = _home
	bear.face(Vector3(sin(_home_facing), 0.0, cos(_home_facing)), true)
	bear.pose = PolarBear.Pose.STAND
	bear.carry(Color.WHITE, false)


# The town pole the village sign hangs on (the bear's old zipline is gone:
# its stand is at the pit's edge now and it walks to town).
func _build_pole() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "TownPole"
	add_child(root)
	var wood: StandardMaterial3D = ShapeKit.mat(POLE_COLOR, 0.9)
	var top: Vector3 = _layout.village_pole_top()
	ShapeKit.stick(root, Vector3(top.x, 0.0, top.z), top + Vector3.UP * 0.25, 0.09, wood)
	ShapeKit.sphere(root, Vector3(0.22, 0.22, 0.22), ShapeKit.mat(ROPE_COLOR, 0.9), top)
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
	var board: MeshInstance3D = ShapeKit.box(root, Vector3(1.9, 0.6, 0.08), wood, Vector3(0.0, 1.8, 0.0))
	ShapeKit.board_label(root, board, "BEARVILLE", 72)
	return root
