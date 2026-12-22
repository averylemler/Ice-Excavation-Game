class_name LineMachineView
extends Node3D
## Shows the Belt Splitters, Sorters, Storage Silos and Ice Polishers from
## LineMachineService's state, each with a sign saying what it is doing; a
## silo fills up, a polisher's wheel spins, and a sorter's belts are numbered
## where they leave it. Loads on the belts are YardView's. Bodies carry meta
## "machine" (their key) so belts can start and end on them. E takes the ice
## (request_take), or opens a sorter's box. Must NOT change game state itself.

## The player pressed E on sorter `id` (the level opens its box).
signal sorter_used(id: int)

const WHEEL_SPEED: float = 7.0

var _service: LineMachineService = null
var _conveyor: ConveyorService = null
var _nodes: Dictionary[int, Dictionary] = {}  # id -> {"body": Interactable, "sign": SignTag, "tags": Array[SignTag]}


## Follows the services. Called once by the level.
func bind(service: LineMachineService, conveyor: ConveyorService) -> void:
	_service = service
	_conveyor = conveyor
	conveyor.line_changed.connect(_rebuild)  # also after layout_changed: the lines trace again
	service.machine_changed.connect(_update)
	_rebuild()


## Machine `id`'s body (tests, screenshots), or null.
func machine_body(id: int) -> Interactable:
	return _nodes[id]["body"] if _nodes.has(id) else null


## Machine `id`'s sign text (tests, debug).
func sign_text(id: int) -> String:
	return (_nodes[id]["sign"] as SignTag).text if _nodes.has(id) else ""


func _process(delta: float) -> void:
	for m: Dictionary in _service.machines:
		if m["kind"] == LineMachineList.POLISHER and _nodes.has(m["id"]) and _polishing(m):
			((_nodes[m["id"]]["body"] as Node).get_node("Model/Wheel") as Node3D).rotate_x(delta * WHEEL_SPEED)


func _rebuild() -> void:
	for id: int in _nodes.keys():
		if _service.machine(id).is_empty() or (_nodes[id]["body"] as Node).get_meta(&"machine") != _service.machine(id)["key"]:
			(_nodes[id]["body"] as Node).queue_free()
			_nodes.erase(id)
	for m: Dictionary in _service.machines:
		var id: int = m["id"]
		if not _nodes.has(id):
			_nodes[id] = _make(m)
		var body: Node3D = _nodes[id]["body"]
		body.global_transform = Transform3D(Basis(Vector3.UP, m["yaw"] as float), m["pos"] as Vector3)
		_place_tags(m, _nodes[id]["tags"] as Array)
		_update(id)


func _make(m: Dictionary) -> Dictionary:
	var kind: String = m["kind"]
	var id: int = m["id"]
	var body: Interactable = Interactable.new()
	body.name = "LineMachine%d" % id
	body.set_meta(&"machine", m["key"])
	var size: Vector3 = LineMachineModels.size_of(kind)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.add_child(shape)
	var model: Node3D = LineMachineModels.build(kind)
	model.name = "Model"
	body.add_child(model)
	add_child(body)
	if kind == LineMachineList.SORTER:
		body.interacted.connect(sorter_used.emit.bind(id))
	else:
		body.interacted.connect(_service.request_take.bind(id))
	var tags: Array[SignTag] = []
	for out: int in (LineMachineList.outs(kind) if kind == LineMachineList.SORTER else 0):
		tags.append(AutomationModels.sign(body, Vector3.ZERO, LineMachineModels.BELT_COLORS[out]))
	return {"body": body, "tags": tags, "sign": AutomationModels.sign(body, Vector3(0.0, size.y + 1.5, 0.0))}


# A number over the start of each of a sorter's belts out.
func _place_tags(m: Dictionary, tags: Array) -> void:
	for out: int in tags.size():
		var tag: SignTag = tags[out]
		var line: Dictionary = _conveyor.line_from("%s/%d" % [m["key"], out])
		var points: PackedVector3Array = line["points"]
		tag.visible = points.size() > 1
		if tag.visible:
			tag.text = "BELT %d" % (out + 1)
			tag.global_position = points[0] + (points[1] - points[0]).normalized() * 1.7 + Vector3.UP * 1.1


func _update(id: int) -> void:
	var m: Dictionary = _service.machine(id)
	if m.is_empty() or not _nodes.has(id):
		return
	var body: Interactable = _nodes[id]["body"]
	var kind: String = m["kind"]
	var held: float = m["litres"]
	var config: AutomationConfig = _service.config
	var lines: PackedStringArray = PackedStringArray([LineMachineList.TITLES[kind].to_upper()])
	match kind:
		LineMachineList.SILO:
			lines.append(IceWeight.of(held, config.silo_litres))
			var share: float = clampf(held / config.silo_litres, 0.0, 1.0)
			var fill: Node3D = body.get_node("Model/Fill")
			fill.visible = share > 0.005
			fill.scale.y = maxf(share, 0.01)
			fill.position.y = 1.4 + 0.9 * share
			body.prompt = "E: fill your pack from the silo (%s)" % IceWeight.text(held)
		LineMachineList.POLISHER:
			var ready: float = m["ready"]
			var clear: float = m["clear"]
			lines.append("polishing" if _polishing(m) else ("full: nothing takes its blocks" if held > ready else "waiting for blocks"))
			lines.append("clear ice %s" % IceWeight.text(clear))
			if ready > clear:
				lines.append("polished blocks %s" % IceWeight.text(ready - clear))
			body.prompt = "E: take the polished blocks into your pack (%s)" % IceWeight.text(ready)
		LineMachineList.SORTER:
			body.prompt = "E: pick which belt each kind of ice rides"
		_:
			body.prompt = "E: take the ice in it into your pack (%s)" % IceWeight.text(held)
	lines.append(_belts_text(m))
	(_nodes[id]["sign"] as SignTag).text = "\n".join(lines)


func _polishing(m: Dictionary) -> bool:
	var ready: float = m["ready"]
	return (m["litres"] as float) - ready > 0.01 and ready + _service.config.block_litres <= _service.config.polisher_stock_litres + 0.01


# Where its ice goes, or what it waits for.
func _belts_text(m: Dictionary) -> String:
	var names: PackedStringArray = PackedStringArray()
	for out: int in LineMachineList.outs(m["kind"] as String):
		var line: Dictionary = _conveyor.line_from("%s/%d" % [m["key"], out])
		if line["connected"]:
			names.append(("%d: " % (out + 1) if m["kind"] == LineMachineList.SORTER else "to: ") + YardView.sink_name(line["sink"] as String))
	if names.is_empty():
		return "start a belt here" if LineMachineList.outs(m["kind"] as String) > 1 else "waiting for a hauler bear"
	if m["stuck"]:
		names.append("waiting: no room ahead")
	return "\n".join(names)
