class_name CaveInView
extends Node3D
## Draws the standing support beams and the cave-in effects (falling ice
## while the roof creaks, a puff of ice dust when it comes down), and tells
## the local player what is happening. READ-ONLY: E on a beam calls
## CaveInService.request_remove_beam(); a caught local player is moved to
## camp here, like the tether does (the player's own PC moves its body).

## A short message for the HUD.
signal message(text: String)

const DUST_COLOR: Color = Color(0.85, 0.93, 1.0, 0.9)

var _service: CaveInService = null
var _player: PlayerController = null
var _camp: Node3D = null
var _beams: Array[SupportBeam] = []


## Follows this service. `camp` is where a caught player is sent.
func bind(service: CaveInService, camp: Node3D) -> void:
	_service = service
	_camp = camp
	service.beams_changed.connect(_rebuild)
	service.warned.connect(_on_warned)
	service.collapsed.connect(_on_collapsed)
	service.caught.connect(_on_caught)
	_rebuild()


## The local player.
func set_player(player: PlayerController) -> void:
	_player = player


## Beam nodes, in list order (tests).
func beam_nodes() -> Array[SupportBeam]:
	return _beams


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


func _on_warned(peer_id: int, spot: Vector3) -> void:
	_burst(spot + Vector3.UP * 2.6, 40, _service.config.warning_seconds, Vector3(0.9, 0.2, 0.9), 0.03)
	if _is_me(peer_id) or _near_me(spot):
		message.emit("The ice is creaking above you! Move away, or put up a support beam (B, Support beam)!")


func _on_collapsed(spot: Vector3) -> void:
	_burst(spot + Vector3.UP, 80, 1.2, Vector3.ONE * _service.config.rubble_radius, 0.06)


func _on_caught(peer_id: int) -> void:
	if _is_me(peer_id) and _camp != null:
		_player.teleport_to(_camp.global_position)


func _is_me(peer_id: int) -> bool:
	return _player != null and is_instance_valid(_player) and peer_id == Net.local_peer_id()


func _near_me(spot: Vector3) -> bool:
	return _player != null and is_instance_valid(_player) \
			and _player.global_position.distance_to(spot) < _service.config.beam_radius


# Falling bits of ice (cosmetic, every PC).
func _burst(at: Vector3, amount: int, seconds: float, extents: Vector3, size: float) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	add_child(p)
	p.global_position = at
	p.amount = amount
	p.lifetime = minf(seconds, 1.5)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.DOWN
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.0
	p.gravity = Vector3.DOWN * 9.8
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3.ONE * size
	mesh.material = ShapeKit.mat(DUST_COLOR, 0.3)
	p.mesh = mesh
	p.emitting = true
	get_tree().create_timer(seconds + p.lifetime).timeout.connect(p.queue_free)
