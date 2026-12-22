class_name VillageDecor
extends Node3D
## What upgrades hang and stand around Bearville (Avery): Town Street Lamps
## puts up lampposts, more of them as the bear finishes buildings
## (VillageLamps says where); Recruiting Posters hangs posters on the lodge's
## front wall and on some lampposts. Until the town has either, one poster
## hangs on the town pole. Listens to UpgradeService.stats_changed, which
## also fires when a save or a join loads the owned upgrades.
## READ-ONLY view: changes no game state.

const LAMPS_UPGRADE: StringName = &"town_lamps"
const POSTERS_UPGRADE: StringName = &"recruiting_posters"
## Lamppost and town pole: how far (m) a poster hangs off their middle.
const POLE_FACE: float = 0.08

var _upgrades: UpgradeService = null
var _config: VillageConfig = null
var _layout: VillageLayout = null
var _buildings: Array[VillageBuilding] = []
var _props: Array[Vector3] = []
var _plan: Array[Dictionary] = []
## Plan index -> its lamppost, while it stands.
var _lamps: Dictionary[int, Node3D] = {}
var _posters: Array[Node3D] = []


## Follows the team's upgrades. `props`: ground other upgrade props take up
## around the square: x, z (m, in VillageView.looks_anchor's space) and radius.
func bind(upgrades: UpgradeService, props: Array[Vector3]) -> void:
	_upgrades = upgrades
	_props = props
	upgrades.stats_changed.connect(refresh)
	_replan()


## The town was (re)placed: `buildings` is the view's own list, so it fills
## as the bear builds.
func set_town(layout: VillageLayout, config: VillageConfig, buildings: Array[VillageBuilding]) -> void:
	_layout = layout
	_config = config
	_buildings = buildings
	_replan()


## Puts up or takes down lampposts and posters to match the upgrades owned
## and the buildings finished.
func refresh() -> void:
	if _upgrades == null or _layout == null:
		return
	var lit: bool = _upgrades.is_owned(LAMPS_UPGRADE)
	for i: int in _plan.size():
		var after: int = _plan[i]["after"]
		var want: bool = lit and (after < 0 or _is_finished(after))
		if want and not _lamps.has(i):
			_lamps[i] = _stand_lamp(_plan[i]["pos"] as Vector3)
		elif not want and _lamps.has(i):
			_lamps[i].queue_free()
			_lamps.erase(i)
	_hang_posters()


## Lampposts standing (tests, debug).
func lamp_count() -> int:
	return _lamps.size()


## Where every lamppost of the finished town goes (see VillageLamps.plan).
func lamp_plan() -> Array[Dictionary]:
	return _plan


## Posters hanging (tests, debug).
func posters() -> Array[Node3D]:
	return _posters


func _replan() -> void:
	if _upgrades == null or _layout == null:
		return
	for i: int in _lamps:
		_lamps[i].queue_free()
	_lamps.clear()
	var taken: Array[Vector3] = []
	for prop: Vector3 in _props:
		var at: Vector3 = _layout.from_square(Vector3(prop.x, 0.0, prop.y))
		taken.append(Vector3(at.x, at.z, prop.z))
	_plan = VillageLamps.plan(_layout, _config, taken)
	refresh()


func _is_finished(index: int) -> bool:
	return index < _buildings.size() and _buildings[index].progress >= 1.0


func _stand_lamp(at: Vector3) -> Node3D:
	var lamp: Node3D = PropKit.build(&"lamppost")
	add_child(lamp)
	lamp.global_position = at
	lamp.rotation.y = _toward_square(at)
	return lamp


func _hang_posters() -> void:
	for poster: Node3D in _posters:
		if is_instance_valid(poster):
			poster.queue_free()
	_posters.clear()
	if not _upgrades.is_owned(POSTERS_UPGRADE):
		return
	for i: int in _buildings.size():
		if _buildings[i].kind == &"lodge" and _is_finished(i):
			for spot: Vector3 in VillageBuildings.LODGE_POSTERS:
				_hang(_buildings[i], spot)
	for i: int in _lamps:
		if i % _config.poster_lamp_every == 0:
			_hang(_lamps[i], Vector3(0.0, _config.poster_height, POLE_FACE))
			_hang(_lamps[i], Vector3(0.0, _config.poster_height, -POLE_FACE)).rotation.y = PI  # both sides
	if _posters.is_empty():  # no lodge and no lampposts yet
		var pole: Vector3 = _layout.village_pole_top()
		var poster: Node3D = _hang(self, Vector3.ZERO)
		poster.rotation.y = atan2(-pole.x, -pole.z)  # toward the camp
		poster.global_position = Vector3(pole.x, _config.poster_height, pole.z) + poster.basis.z * POLE_FACE


func _hang(on: Node3D, at: Vector3) -> Node3D:
	var poster: Node3D = PropKit.build(&"bear_poster")
	on.add_child(poster)
	poster.position = at
	_posters.append(poster)
	return poster


func _toward_square(at: Vector3) -> float:
	var to: Vector3 = _layout.centre() - at
	return atan2(to.x, to.z)
