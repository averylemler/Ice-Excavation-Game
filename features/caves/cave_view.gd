class_name CaveView
extends Node3D
## Shows the hidden caves' chests (one CaveChest per cave, in pit space: a
## child of the PitTerrain) and tells the local player when they step into a
## cave for the first time. READ-ONLY: E on a chest calls CaveService.request_open().

## Emitted on this PC when the local player first steps into a cave.
signal cave_entered(index: int)
## Emitted on this PC when a chest opens (text for the HUD).
signal message(text: String)

const CHECK_SECONDS: float = 0.5

var _service: CaveService = null
var _player: Node3D = null
var _chests: Array[CaveChest] = []
var _entered: Dictionary[int, bool] = {}
var _wait: float = 0.0


## Follows this service.
func bind(service: CaveService) -> void:
	_service = service
	service.caves_changed.connect(_rebuild)
	service.chest_opened.connect(_on_chest_opened)
	_rebuild()


## The local player (for "you found a cave").
func set_player(player: Node3D) -> void:
	_player = player


## The chest nodes, in cave order (tests, cheats).
func chests() -> Array[CaveChest]:
	return _chests


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _player == null or not is_instance_valid(_player) or _service == null:
		return
	_wait = CHECK_SECONDS
	var p: Vector3 = to_local(_player.global_position + Vector3.UP * 0.9)
	for i: int in _service.caves.size():
		if _entered.has(i):
			continue
		var box: AABB = _service.caves[i]["box"]
		if box.has_point(p) and CaveLayout.distance(_service.caves[i], p) < 0.0:
			_entered[i] = true
			cave_entered.emit(i)


func _rebuild() -> void:
	for chest: CaveChest in _chests:
		chest.queue_free()
	_chests.clear()
	_entered.clear()
	for i: int in _service.caves.size():
		var chest: CaveChest = CaveChest.new()
		chest.name = "Chest%d" % i
		chest.index = i
		add_child(chest)
		chest.build(_service.config)
		chest.position = _service.caves[i]["chest"]
		chest.rotation.y = float(i) * 1.7
		chest.interacted.connect(_service.request_open.bind(i))
		_chests.append(chest)


func _on_chest_opened(index: int, upgrade_id: StringName, money: int, by_peer: int, fresh: bool) -> void:
	if index < 0 or index >= _chests.size():
		return
	var reward: String = Format.money(money)
	var def: UpgradeDefinition = GameSession.upgrades.get_definition(upgrade_id) if GameSession.upgrades != null else null
	if def != null:
		reward = def.display_name
	_chests[index].set_opened(true, reward)
	if not fresh:
		return
	var who: String = "You" if by_peer == Net.local_peer_id() else "A friend"
	if def != null:
		message.emit("%s opened a cave chest: %s! %s" % [who, def.display_name, def.description.trim_prefix("Found in a cave: ")])
	else:
		message.emit("%s opened a cave chest: %s inside!" % [who, reward])
