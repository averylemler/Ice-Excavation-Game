class_name CaveInView
extends Node3D
## Draws the standing support beams and every cave-in on its way
## (CaveInEffect: cracks, falling ice, sounds), shakes the local player's
## camera near one, and says when a roof holds. The warning on screen is
## CaveInAlert. READ-ONLY: E on a beam calls
## CaveInService.request_remove_beam(). A caught player dies: the level's
## PitSiteSurvival listens to CaveInService for that.

## A short message for the HUD.
signal message(text: String)

var _service: CaveInService = null
var _player: PlayerController = null
var _terrain: PitTerrain = null
var _beams: Array[SupportBeam] = []
var _effects: Array[CaveInEffect] = []
var _shaking: bool = false


## Follows this service; cracks are drawn on `terrain`'s ice.
func bind(service: CaveInService, terrain: PitTerrain) -> void:
	_service = service
	_terrain = terrain
	service.beams_changed.connect(_rebuild)
	service.warned.connect(_on_warned)
	service.settled.connect(_on_settled)
	service.falling.connect(_on_falling)
	service.collapsed.connect(_on_collapsed)
	service.pit_reset.connect(_clear)
	_rebuild()


## The local player.
func set_player(player: PlayerController) -> void:
	_player = player


## Beam nodes, in list order (tests).
func beam_nodes() -> Array[SupportBeam]:
	return _beams


## Cave-ins being shown (tests).
func effects() -> Array[CaveInEffect]:
	return _effects


func _rebuild() -> void:
	for beam: SupportBeam in _beams:
		beam.queue_free()
	_beams.clear()
	for i: int in _service.beams.size():
		var data: Dictionary = _service.beams[i]
		var beam: SupportBeam = SupportBeam.new()
		beam.name = "Beam%d" % i
		add_child(beam)
		var height: float = data["height"]
		beam.build(height)
		beam.global_position = data["pos"]
		beam.interacted.connect(_service.request_remove_beam.bind(i))
		_beams.append(beam)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var amount: float = 0.0
	for effect: CaveInEffect in _effects:
		var near: float = 1.0 - _player.global_position.distance_to(effect.spot()) / _service.config.shake_radius
		amount = maxf(amount, effect.shake() * clampf(near * 1.5, 0.0, 1.0))
	if amount > 0.0 or _shaking:
		_player.camera.h_offset = randf_range(-amount, amount)
		_player.camera.v_offset = randf_range(-amount, amount)
		_shaking = amount > 0.0


func _on_warned(_peer_id: int, spot: Vector3) -> void:
	var effect: CaveInEffect = CaveInEffect.new()
	add_child(effect)
	effect.start(_terrain, _service.config, spot)
	_effects.append(effect)


func _on_settled(spot: Vector3, braced: bool) -> void:
	var effect: CaveInEffect = _take(spot)
	if effect != null:
		effect.settle()
	if is_instance_valid(_player) and _player.global_position.distance_to(spot) < _service.config.shake_radius:
		message.emit("The support beam holds the roof up. You're safe here." if braced else "The ice settles. The roof holds.")


func _on_falling(spot: Vector3, _trapped: PackedInt32Array) -> void:
	for effect: CaveInEffect in _effects:
		if effect.spot().is_equal_approx(spot):
			effect.fall()


func _on_collapsed(spot: Vector3) -> void:
	var effect: CaveInEffect = _take(spot)
	if effect != null:
		effect.finish()


func _clear() -> void:
	for effect: CaveInEffect in _effects:
		effect.queue_free()
	_effects.clear()


# The effect at `spot`, no longer in the list (it ends by itself), or null.
func _take(spot: Vector3) -> CaveInEffect:
	for effect: CaveInEffect in _effects:
		if effect.spot().is_equal_approx(spot):
			_effects.erase(effect)
			return effect
	return null
