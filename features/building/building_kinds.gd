class_name BuildingKinds
## The blueprint kinds for everything built around camp: lampposts, hole
## covers, bridges and decor (one per BuildPiece). Free to place, built with
## ice from your pack. Called once by the level (PitSiteBuilding).
## Must NOT hold game state.

## Built pieces keep this far apart (m): one inside the other looks broken.
const GAP: float = 0.3


## Registers a kind for every piece with `blueprints`.
static func register(blueprints: BlueprintService, service: BuildingService) -> void:
	for def: BuildPiece in service.config.pieces:
		blueprints.register_kind(_kind(def, service))


static func _kind(def: BuildPiece, service: BuildingService) -> BlueprintKind:
	var id: StringName = def.id
	var k: BlueprintKind = BlueprintKind.new()
	k.id = id
	k.title = def.title
	k.litres = def.build_litres
	k.solid = false
	k.sign_height = 1.9
	k.unlocked = service.unlocked.bind(id)
	k.locked_text = "Buy %s in the tool shop first." % def.title
	k.limit = service.limit.bind(id)
	k.built_count = service.count.bind(id)
	k.build = func(a: Vector3, b: Vector3, yaw: float) -> void: service.host_build(id, a, b, yaw)
	match def.kind:
		BuildPiece.Kind.COVER:
			k.fit = func(aim: BlueprintAim) -> Dictionary: return _fit_cover(id, aim, service)
			k.refusal = func(a: Vector3, b: Vector3) -> String: return _cover_refusal(id, a, b, service)
			k.model = func(_a: Vector3, _b: Vector3) -> Node3D:
				var root: Node3D = Node3D.new()
				PropKit.hole_cover(root, service.config.cover_size)
				return root
		BuildPiece.Kind.BRIDGE:
			k.fit = func(aim: BlueprintAim) -> Dictionary: return _fit_bridge(id, aim, service)
			k.refusal = func(a: Vector3, b: Vector3) -> String:
				var span: Dictionary = service.spot_for(id, a, atan2(b.x - a.x, b.z - a.z))
				var ok: bool = not span.is_empty() and (span["b"] as Vector3).distance_to(b) < 1.0
				return "" if ok else "A bridge goes from the camp deck out to the pit's edge."
			k.model = func(a: Vector3, b: Vector3) -> Node3D:
				var root: Node3D = Node3D.new()
				PropKit.bridge(root, Vector2(b.x - a.x, b.z - a.z).length(), service.config.bridge_width)
				return root
		_:
			k.fit = func(aim: BlueprintAim) -> Dictionary:
				var at: Vector3 = aim.floor_point()
				return BlueprintAim.spot(at, at, aim.yaw)  # its front faces you
			k.refusal = func(a: Vector3, _b: Vector3) -> String: return _taken(a, GAP, service)
			k.model = func(_a: Vector3, _b: Vector3) -> Node3D: return PropKit.build(def.prop)
	return k


# A cover lies over the hole, where the look ray passes the hole's rim, not
# down where the look ray ends. The rim's height depends on the spot, so
# this goes back and forth a few times.
static func _fit_cover(id: StringName, aim: BlueprintAim, service: BuildingService) -> Dictionary:
	var at: Vector3 = aim.at_height(aim.feet.y)
	for i: int in 3:
		at = aim.at_height(service.cover_rest(at, aim.yaw))
	var over: Dictionary = service.spot_for(id, at, aim.yaw)
	return over if not over.is_empty() else BlueprintAim.spot(at, at, aim.yaw)


static func _cover_refusal(id: StringName, a: Vector3, b: Vector3, service: BuildingService) -> String:
	if service.spot_for(id, a, atan2(b.x - a.x, b.z - a.z)).is_empty():
		return "Point at a hole in the ice to cover it."
	return _taken(a, service.config.cover_size * 0.5, service)


# From the deck spot nearest to where you look, the way you face.
static func _fit_bridge(id: StringName, aim: BlueprintAim, service: BuildingService) -> Dictionary:
	var from: Vector3 = service.on_deck_nearest(aim.pos)
	var span: Dictionary = service.spot_for(id, from, aim.yaw + PI)
	return span if not span.is_empty() else BlueprintAim.spot(from, from + aim.forward() * 3.0, aim.yaw + PI)


static func _taken(at: Vector3, gap: float, service: BuildingService) -> String:
	for p: Dictionary in service.pieces:
		if (p["pos"] as Vector3).distance_to(at) < gap:
			return "Something is built here already."
	return ""
