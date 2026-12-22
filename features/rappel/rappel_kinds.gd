class_name RappelKinds
## The blueprint kind for rappel ropes: free to place, built with ice from
## your pack. The rope goes over the first edge in the direction you point:
## from a hook at the lip straight down to the floor below.
## Called once by the level. Must NOT hold game state.

const STEP: float = 0.2
const PAST_EDGE: float = 0.25
## The lip is the highest floor in this many steps before the drop (edges are rounded).
const LIP_STEPS: int = 5


## Registers the rope with `blueprints`.
static func register(blueprints: BlueprintService, rappel: RappelService) -> void:
	var k: BlueprintKind = BlueprintKind.new()
	k.id = &"rappel_rope"
	k.title = "Rappel rope"
	k.litres = rappel.config.rope_build_litres
	k.max_count = rappel.config.max_ropes
	k.unlocked = rappel.has_hooks
	k.built_count = func() -> int: return rappel.ropes.size()
	k.solid = false
	k.fit = func(aim: BlueprintAim) -> Dictionary: return find_edge(aim, rappel.config)
	k.refusal = func(a: Vector3, b: Vector3) -> String: return rappel.rope_refusal(a, b.y)
	k.build = func(a: Vector3, b: Vector3, _yaw: float) -> void: rappel.host_build_rope(a, b.y)
	k.model = func(a: Vector3, b: Vector3) -> Node3D:
		var root: Node3D = Node3D.new()
		Rope.add_model(root, maxf(a.y - b.y, 0.1), ShapeKit.mat(Color(0.85, 0.35, 0.12)), ShapeKit.mat(Color(0.55, 0.57, 0.6), 0.35))
		return root
	blueprints.register_kind(k)


## Where a rope hangs when the player points along `aim`: {"a": the hook,
## "b": the floor below it}. With no drop that way, a short rope at the
## crosshair (rope_refusal says why not).
static func find_edge(aim: BlueprintAim, config: RappelConfig) -> Dictionary:
	var way: Vector3 = Vector3(aim.pos.x - aim.feet.x, 0.0, aim.pos.z - aim.feet.z)
	way = way.normalized() if way.length() > STEP else aim.forward()
	var reach: float = _clear_distance(aim, way, config.edge_search)
	var lips: Array[float] = [aim.feet.y]
	var d: float = STEP
	while d <= reach:
		var floor_y: float = aim.floor_y(aim.feet + way * d + Vector3.UP * 0.6)
		var lip: float = lips.max()
		if lip - floor_y >= config.min_drop:
			var at: Vector3 = aim.feet + way * (d + PAST_EDGE)
			var top: Vector3 = Vector3(at.x, lip + 0.3, at.z)
			var bottom: float = minf(floor_y, aim.floor_y(Vector3(at.x, lip + 0.6, at.z)))
			return BlueprintAim.spot(top, Vector3(top.x, bottom, top.z), aim.yaw)
		lips.append(floor_y)
		if lips.size() > LIP_STEPS:
			lips.pop_front()
		d += STEP
	return BlueprintAim.spot(aim.pos + Vector3.UP * 0.5, aim.pos, aim.yaw)


# How far `way` is open at knee height (no looking for edges inside a wall).
static func _clear_distance(aim: BlueprintAim, way: Vector3, reach: float) -> float:
	var from: Vector3 = aim.feet + Vector3.UP * 0.6
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + way * reach,
			PhysicsLayers.ICE_WALK | PhysicsLayers.WORLD)
	query.exclude = aim.exclude
	var hit: Dictionary = aim.space.intersect_ray(query)
	return reach if hit.is_empty() else from.distance_to(hit["position"] as Vector3)
