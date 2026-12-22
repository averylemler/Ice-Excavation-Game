class_name BlueprintView
extends Node3D
## Shows every blueprint from BlueprintService: the machine (or belt) as a
## glowing blue outline that fills in with its real colours from the bottom
## up (a belt: from its start to its end) as ice goes in, rising smoothly
## to each new fill. A sign says how much ice it still needs. E on one
## pours your pack in (request_fill); X is handled by the placer.
## READ-ONLY view: changes no game state itself.

var _service: BlueprintService = null
var _rise_seconds: float = 0.8
var _nodes: Dictionary[int, Dictionary] = {}  # id -> {"body", "solid", "ghost", "sign", "box", "shown"}


## Follows `service`; fills rise over `rise_seconds`. Called once by the level.
func bind(service: BlueprintService, rise_seconds: float = 0.8) -> void:
	_service = service
	_rise_seconds = maxf(rise_seconds, 0.05)
	service.blueprints_changed.connect(_on_changed)
	_on_changed()


## The share (0..1) blueprint `id` shows as built right now (tests, debug), or -1.
func shown_share(id: int) -> float:
	return _nodes[id]["shown"] if _nodes.has(id) else -1.0


## The aimable body of blueprint `id` (tests), or null.
func body(id: int) -> Interactable:
	return _nodes[id]["body"] if _nodes.has(id) else null


func _process(delta: float) -> void:
	for id: int in _nodes:
		var at: int = _service.index_of(id)
		if at < 0:
			continue
		var bp: Dictionary = _service.blueprints[at]
		var nodes: Dictionary = _nodes[id]
		var goal: float = clampf((bp["have"] as float) / maxf(bp["need"] as float, 0.01), 0.0, 1.0)
		var shown: float = nodes["shown"]
		if is_equal_approx(shown, goal) and nodes.has("cut"):
			continue
		nodes["shown"] = move_toward(shown, goal, delta / _rise_seconds)
		_cut(bp, nodes)


func _on_changed() -> void:
	var alive: Dictionary[int, bool] = {}
	for bp: Dictionary in _service.blueprints:
		var id: int = bp["id"]
		alive[id] = true
		if not _nodes.has(id):
			_nodes[id] = _make(bp)
		_label(bp, _nodes[id])
	for id: int in _nodes.keys():
		if not alive.has(id):
			(_nodes[id]["body"] as Node).queue_free()
			_nodes.erase(id)


func _make(bp: Dictionary) -> Dictionary:
	var kind: BlueprintKind = _service.kind(bp["kind"] as StringName)
	var a: Vector3 = bp["a"]
	var b: Vector3 = bp["b"]
	var body: Interactable = Interactable.new()
	body.name = "Blueprint%d" % bp["id"]
	body.set_meta(&"blueprint_id", bp["id"])
	add_child(body)
	if not kind.solid:
		body.collision_layer = PhysicsLayers.INTERACTABLE
	var flat: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	if kind.is_run and flat.length() > 0.01:
		body.global_transform = Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP), a)
	else:
		body.global_transform = Transform3D(Basis(Vector3.UP, bp["yaw"] as float), a)
	var solid: Node3D = kind.model.call(a, b) as Node3D
	var ghost: Node3D = kind.model.call(a, b) as Node3D
	for model: Node3D in [solid, ghost]:
		body.add_child(model)
		model.transform = Transform3D.IDENTITY  # the body already stands at a, facing the way
	BlueprintLook.make_solid(solid)
	BlueprintLook.make_ghost(ghost)
	BlueprintLook.set_tint(ghost, BlueprintLook.GHOST_TINT)
	var box: AABB = BlueprintLook.bounds(ghost)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var cube: BoxShape3D = BoxShape3D.new()
	cube.size = Vector3(maxf(box.size.x, 0.4), maxf(box.size.y, 0.4), maxf(box.size.z, 0.4))
	shape.shape = cube
	shape.position = box.get_center()
	body.add_child(shape)
	var sign: SignTag = null
	if not kind.is_run:
		sign = SignTag.make(body, Vector3(0.0, minf(box.end.y + 0.7, kind.sign_height), 0.0), "", BlueprintLook.GHOST_TINT)
	var nodes: Dictionary = {"body": body, "solid": solid, "ghost": ghost, "sign": sign, "box": box,
		"shown": clampf((bp["have"] as float) / maxf(bp["need"] as float, 0.01), 0.0, 1.0)}
	var id: int = bp["id"]
	body.interacted.connect(func() -> void: _service.request_fill(id))
	_cut(bp, nodes)
	return nodes


func _label(bp: Dictionary, nodes: Dictionary) -> void:
	var kind: BlueprintKind = _service.kind(bp["kind"] as StringName)
	var need: float = bp["need"]
	var have: float = bp["have"]
	var paid: int = bp["paid"]
	var body: Interactable = nodes["body"]
	body.prompt = "E: fill the %s blueprint with ice from your pack (%s)   X: cancel it%s" % [
		kind.title, IceWeight.of(have, need), " (%s back)" % Format.money(paid) if paid > 0 else ""]
	var sign: SignTag = nodes["sign"]
	if sign != null:
		sign.text = "%s BLUEPRINT\nice %s\nE: fill with ice" % [kind.title.to_upper(), IceWeight.of(have, need)]


# Puts the cut plane where the shown share of the blueprint is built.
func _cut(bp: Dictionary, nodes: Dictionary) -> void:
	var share: float = nodes["shown"]
	var kind: BlueprintKind = _service.kind(bp["kind"] as StringName)
	var body: Node3D = nodes["body"]
	var normal: Vector3 = Vector3.UP
	var distance: float = 0.0
	if kind.is_run:
		var a: Vector3 = bp["a"]
		var b: Vector3 = bp["b"]
		var flat: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
		normal = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
		distance = a.dot(normal) + flat.length() * share
	else:
		var box: AABB = nodes["box"]
		distance = body.global_position.y + box.position.y + box.size.y * share
	# Nothing built yet: keep the plane just under the model so no sliver shows.
	if share <= 0.001:
		distance -= 0.05
	nodes["cut"] = true
	BlueprintLook.set_cut(nodes["solid"] as Node3D, normal, distance)
	BlueprintLook.set_cut(nodes["ghost"] as Node3D, normal, distance)
