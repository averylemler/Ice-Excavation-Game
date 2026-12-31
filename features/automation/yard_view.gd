class_name YardView
extends Node3D
## Shows the machines beside the pit from the services' state: every Hopper
## (filling up), Block Compactor (pressing blocks), Trading Chute (a "+$"
## for each sale) and built belt, with arrows pointing and sliding the way
## the ice really rides (AutomationLine.flow_all), and loads riding the
## lines. Each machine's body carries meta "machine" = its key ("h:<id>",
## "c:<id>", "t:<id>") so the placer can start or end a belt on it.
## Pressing E calls request_*. Must NOT change game state itself.

## A hint for the HUD.
signal message(text: String)

var _hopper: HopperService = null
var _conveyor: ConveyorService = null
var _machines: Node3D = Node3D.new()
var _belts: Node3D = Node3D.new()
var _bodies: Dictionary[String, Dictionary] = {}  # key -> {"body": Interactable, "sign": SignTag}
var _moving: Array[Dictionary] = []  # {"node", "points", "length", "t", "dur"}


## Connects to the services and builds what is there. Called once by the level.
func bind(hopper: HopperService, conveyor: ConveyorService) -> void:
	_hopper = hopper
	_conveyor = conveyor
	_machines.name = "Machines"
	add_child(_machines)
	_belts.name = "Belts"
	add_child(_belts)
	hopper.hopper_changed.connect(_update_signs)
	conveyor.line_changed.connect(_rebuild)
	conveyor.compactor_changed.connect(func(_id: int) -> void: _update_signs())
	conveyor.load_released.connect(_on_load_released)
	conveyor.block_pressed.connect(_on_block_pressed)
	conveyor.sold_at.connect(_on_sold)
	_rebuild()


## The arrows drawn on built belt `index` (tests, debug), or null.
func belt_arrows(index: int) -> BeltArrows:
	for child: Node in _belts.get_children():
		var at: int = child.get_meta(&"belt_index", -1)
		if not child is Interactable and at == index and not child.is_queued_for_deletion():
			return child.get_node("Arrows") as BeltArrows
	return null


## The body of machine `key` (tests, debug), or null.
func machine_body(key: String) -> Interactable:
	return _bodies[key]["body"] if _bodies.has(key) else null


## Number of loads riding the belts right now (tests, debug).
func moving_count() -> int:
	return _moving.size()


func _process(delta: float) -> void:
	for i: int in range(_moving.size() - 1, -1, -1):
		var entry: Dictionary = _moving[i]
		entry["t"] = (entry["t"] as float) + delta
		var f: float = clampf((entry["t"] as float) / (entry["dur"] as float), 0.0, 1.0)
		var node: Node3D = entry["node"]
		var points: PackedVector3Array = entry["points"]
		node.global_position = AutomationLine.point_along(points, f * (entry["length"] as float)) \
				+ Vector3.UP * (AutomationModels.BELT_HEIGHT + 0.2)
		if f >= 1.0:
			node.queue_free()
			_moving.remove_at(i)


# Machines and belts changed: build every body and belt again.
func _rebuild() -> void:
	for child: Node in _machines.get_children() + _belts.get_children():
		child.queue_free()
	_bodies.clear()
	for h: Dictionary in _hopper.hoppers:
		var key: String = "h:%d" % h["id"]
		var body: Interactable = _add_machine(key, AutomationModels.hopper(), Vector3(2.6, 2.6, 2.6), h, 3.3)
		body.interacted.connect(_hopper.request_take.bind(h["id"]))
	for c: Dictionary in _conveyor.compactors:
		var body: Interactable = _add_machine("c:%d" % c["id"], AutomationModels.compactor(),
				AutomationModels.COMPACTOR_SIZE, c, 3.0)
		body.interacted.connect(_conveyor.request_take_blocks.bind(c["id"]))
	for t: Dictionary in _conveyor.chutes:
		var body: Interactable = _add_machine("t:%d" % t["id"], AutomationModels.chute(), AutomationModels.CHUTE_SIZE, t, 2.9)
		body.prompt = "Trading Chute: belts bring ice or blocks here and it sells them for you"
		body.interacted.connect(func() -> void: message.emit("Lay a belt from a Hopper or a Block Compactor into the chute. It sells whatever arrives."))
	_build_belts()
	_update_signs()


func _add_machine(key: String, model: Node3D, size: Vector3, m: Dictionary, sign_y: float) -> Interactable:
	var body: Interactable = Interactable.new()
	body.name = key.replace(":", "_")
	body.set_meta(&"machine", key)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.add_child(shape)
	model.name = "Model"
	body.add_child(model)
	_machines.add_child(body)
	body.global_position = m["pos"]
	body.rotation.y = m["yaw"]
	_bodies[key] = {"body": body, "sign": AutomationModels.sign(body, Vector3(0.0, sign_y, 0.0))}
	return body


func _build_belts() -> void:
	var flows: Array[Dictionary] = AutomationLine.flow_all(_conveyor.belts, _conveyor.lines)
	for i: int in _conveyor.belts.size():
		var a: Vector3 = flows[i]["from"]
		var b: Vector3 = flows[i]["to"]
		var live: bool = flows[i]["live"]
		var body: Interactable = Interactable.new()
		body.set_meta(&"belt_index", i)
		body.prompt = "X: take this belt down   (%s)" % ("ice rides the way the green arrows point" if live
				else "not joined to a line yet: end it on a machine that takes ice")
		var flat: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(AutomationModels.BELT_WIDTH, 0.3, maxf(flat.length(), 0.1))
		shape.shape = box
		body.add_child(shape)
		_belts.add_child(body)
		body.global_transform = Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP) if flat.length() > 0.01 else Basis.IDENTITY,
				(a + b) * 0.5 + Vector3.UP * AutomationModels.BELT_HEIGHT)
		var model: Node3D = AutomationModels.belt(a, b, live, _conveyor.config.belt_speed)
		model.set_meta(&"belt_index", i)
		_belts.add_child(model)
		model.global_position = a


func _update_signs() -> void:
	var cap: float = _hopper.config.hopper_capacity
	for h: Dictionary in _hopper.hoppers:
		var key: String = "h:%d" % h["id"]
		if not _bodies.has(key):
			continue
		var body: Interactable = _bodies[key]["body"]
		var have: float = h["litres"]
		var fill: Node3D = body.get_node("Model/Fill")
		var share: float = clampf(have / cap, 0.0, 1.0)
		fill.visible = share > 0.005
		fill.scale = Vector3(lerpf(0.4, 1.0, share), maxf(share, 0.01), lerpf(0.4, 1.0, share))
		fill.position.y = 1.6 + share * 0.5
		(body.get_node("Model/Gauge") as Node3D).scale.y = maxf(share, 0.01)
		var line: Dictionary = _conveyor.line_from(key)
		(_bodies[key]["sign"] as SignTag).text = "%s\n%s\n%s" % [_hopper.names.name_of(h["id"] as int), IceWeight.of(have, cap),
				("belt to: " + sink_name(line["sink"] as String)) if line["connected"] else "lay a belt from here"]
		body.prompt = "E: fill your pack from the hopper (%s)\nRight-click: rename this hopper" % IceWeight.text(have)
	for c: Dictionary in _conveyor.compactors:
		var key: String = "c:%d" % c["id"]
		if not _bodies.has(key):
			continue
		var fed: bool = false
		for line: Dictionary in _conveyor.lines:
			fed = fed or (line["connected"] and line["sink"] == key)
		var out: Dictionary = _conveyor.line_from(key)
		var stock: float = c["stock"]
		(_bodies[key]["sign"] as SignTag).text = "BLOCK COMPACTOR\n%s\n%s\n%s" % [IceWeight.of(c["litres"] as float, _conveyor.config.block_litres),
				"line connected" if fed else "lay a belt from a hopper to here",
				("blocks ride to: " + sink_name(out["sink"] as String)) if out["connected"] else "blocks waiting: %s" % IceWeight.text(stock)]
		(_bodies[key]["body"] as Interactable).prompt = "E: take the blocks into your pack (%s)" % IceWeight.text(stock)
	for t: Dictionary in _conveyor.chutes:
		var key: String = "t:%d" % t["id"]
		if _bodies.has(key):
			(_bodies[key]["sign"] as SignTag).text = "TRADING CHUTE\nsells what the belt brings"


## What signs call the machine `sink` at a line's end.
static func sink_name(sink: String) -> String:
	if sink.begins_with("c:"):
		return "BLOCK COMPACTOR"
	if sink.begins_with("t:"):
		return "TRADING CHUTE"
	return LineMachineList.TITLES[sink[0]].to_upper() if LineMachineList.is_key(sink) else "THE BEAR SHOP"


func _on_load_released(source: String, amount: float, seconds: float, form: int) -> void:
	var line: Dictionary = _conveyor.line_from(source)
	var points: PackedVector3Array = line["points"]
	if points.size() < 2:
		return
	var size: float = 0.5 if form != IceLoad.Form.LOOSE else clampf(pow(amount / 1000.0, 1.0 / 3.0), 0.15, 0.4)
	var cube: MeshInstance3D = AutomationModels.ice_cube(size)
	if form == IceLoad.Form.CLEAR or form == IceLoad.Form.POLISHED:
		cube.material_override = AutomationModels.material("clear" if form == IceLoad.Form.CLEAR else "polished")
	add_child(cube)
	_moving.append({"node": cube, "points": points, "length": line["length"], "t": 0.0, "dur": maxf(seconds, 0.1)})


func _on_block_pressed(id: int, dollars: int) -> void:
	var key: String = "c:%d" % id
	if _bodies.has(key):
		_stamp((_bodies[key]["body"] as Node).get_node("Model/Plate") as Node3D)
	if not _bodies.has(key) or _conveyor.line_from(key)["connected"]:
		return  # a block riding on shows on the belt instead
	var body: Interactable = _bodies[key]["body"]
	var block: MeshInstance3D = AutomationModels.ice_cube(0.55)
	body.add_child(block)
	block.position = Vector3(0.0, 0.7, AutomationModels.COMPACTOR_SIZE.z * 0.5 + 0.4)
	_pop_label(body, block.position + Vector3.UP * 0.6, dollars, block)


# A compactor's plate comes down on the block and goes back up.
func _stamp(plate: Node3D) -> void:
	var tween: Tween = plate.create_tween()
	tween.tween_property(plate, "position:y", AutomationModels.PLATE_DOWN, 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(plate, "position:y", AutomationModels.PLATE_UP, 0.7).set_delay(0.15).set_trans(Tween.TRANS_SINE)


func _on_sold(sink: String, dollars: int) -> void:
	if _bodies.has(sink):
		var body: Interactable = _bodies[sink]["body"]
		_pop_label(body, Vector3(0.0, AutomationModels.CHUTE_SIZE.y + 0.8, 0.0), dollars, null)


# A green "+$N" that floats up and fades (and the block with it, if any).
func _pop_label(body: Node3D, at: Vector3, dollars: int, block: Node3D) -> void:
	var label: SignTag = AutomationModels.sign(body, at, UiStyle.config().green)
	label.text = "+%s" % Format.money(dollars)
	var tween: Tween = create_tween().set_parallel()
	if block != null:
		tween.tween_property(block, "position:y", 1.6, 1.6)
	tween.tween_property(label, "position:y", at.y + 0.8, 1.6)
	tween.chain().tween_callback(func() -> void:
		if block != null:
			block.queue_free()
		label.queue_free())
