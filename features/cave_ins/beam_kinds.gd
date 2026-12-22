class_name BeamKinds
## The blueprint kind for support beams: free to place, built with ice from
## your pack. Stands on the floor you point at, up to the ice roof.
## Called once by the level. Must NOT hold game state.


## Registers the beam with `blueprints`.
static func register(blueprints: BlueprintService, service: CaveInService) -> void:
	var k: BlueprintKind = BlueprintKind.new()
	k.id = &"support_beam"
	k.title = "Support beam"
	k.litres = service.config.beam_build_litres
	k.limit = service.beam_limit
	k.unlocked = func() -> bool: return service.beam_limit() > 0
	k.built_count = service.player_beam_count
	k.solid = false
	k.sign_height = 1.6
	k.fit = func(aim: BlueprintAim) -> Dictionary:
		var at: Vector3 = aim.floor_point()
		var roof: float = service.roof_above(at, service.config.beam_max_height)
		return BlueprintAim.spot(at, at + Vector3.UP * (roof if roof > 0.0 else 2.0), aim.yaw)
	k.refusal = func(a: Vector3, _b: Vector3) -> String: return service.beam_refusal(a)
	k.build = func(a: Vector3, b: Vector3, _yaw: float) -> void: service.host_build_beam(a, b.y - a.y)
	k.model = func(a: Vector3, b: Vector3) -> Node3D:
		var root: Node3D = Node3D.new()
		SupportBeam.add_model(root, b.y - a.y)
		return root
	blueprints.register_kind(k)
