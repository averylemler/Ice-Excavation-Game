class_name Footsteps
extends Node3D
## Steps, ladder rungs and landings for every player, from how far they
## moved since the last step (so friends' steps need no network messages).
## What is underfoot picks the sound: snow, ice, or whatever the ground's
## "step_sound" meta says (wood on the deck, boardwalk and bridges).
## Must NOT move players.

## A jump of more than this in one frame is a teleport, not a walk (m).
const TELEPORT_M: float = 1.5
## How fast a friend's measured speed follows their real one (per second).
const FRIEND_FOLLOW: float = 6.0
const PROBE_UP: float = 0.4
const PROBE_DOWN: float = 0.35

var _config: AudioConfig = AudioConfig.shared()
var _players: Node = null
var _walks: Dictionary[int, Dictionary] = {}  # player instance id -> {"at", "walked", "climbed", "fall", "speed"}


## `players` holds every player's node.
func bind(players: Node) -> void:
	_players = players


## Sound id of a step on `collider`.
static func surface(collider: Object) -> StringName:
	var body: CollisionObject3D = collider as CollisionObject3D
	if body == null:
		return &"step_snow"
	if body.has_meta(&"step_sound"):
		return body.get_meta(&"step_sound")
	if body.collision_layer & (PhysicsLayers.ICE_WALK | PhysicsLayers.ICE | PhysicsLayers.SPECIMEN):
		return &"step_ice"
	return &"step_wood" if body is Interactable else &"step_snow"


func _physics_process(delta: float) -> void:
	if _players == null or delta <= 0.0:
		return
	for child: Node in _players.get_children():
		var player: PlayerController = child as PlayerController
		if player != null:
			_follow(player, delta)
	if _walks.size() > _players.get_child_count():  # someone left
		for id: int in _walks.keys():
			if not is_instance_id_valid(id):
				_walks.erase(id)


func _follow(player: PlayerController, delta: float) -> void:
	var at: Vector3 = player.global_position
	var walk: Dictionary = _walks.get_or_add(player.get_instance_id(), {"at": at, "walked": 0.0, "climbed": 0.0, "fall": 0.0, "speed": Vector2.ZERO})
	var moved: Vector3 = at - (walk["at"] as Vector3)
	walk["at"] = at
	if moved.length() > TELEPORT_M or player.noclip:
		walk["fall"] = 0.0
		return
	var flat: float = Vector2(moved.x, moved.z).length()
	# Friends move in small jumps, one per network update: even those out.
	var follow: float = 1.0 if player.is_multiplayer_authority() else minf(1.0, delta * FRIEND_FOLLOW)
	var pace: Vector2 = (walk["speed"] as Vector2).lerp(Vector2(flat, -moved.y) / delta, follow)
	walk["speed"] = pace
	var speed: float = pace.x
	var falling: float = pace.y
	var fell: float = walk["fall"]
	if falling > _config.land_speed:
		walk["fall"] = maxf(fell, falling)
	elif fell > 0.0:
		walk["fall"] = 0.0
		if not _ground(at).is_empty():
			walk["walked"] = 0.0
			Sfx.at(self, &"land", at, lerpf(-10.0, 0.0, clampf(inverse_lerp(_config.land_speed, _config.land_full_speed, fell), 0.0, 1.0)))
			return
	walk["walked"] = (walk["walked"] as float) + flat
	walk["climbed"] = (walk["climbed"] as float) + absf(moved.y)
	if walk["walked"] >= _config.stride_base + _config.stride_per_speed * speed:
		# No ground (in the air, or the ice's surface was rebuilt this very frame):
		# the step is kept and comes as soon as there is some.
		var ground: Dictionary = _ground(at)
		if not ground.is_empty():
			walk["walked"] = 0.0
			walk["climbed"] = 0.0
			Sfx.at(self, surface(ground["collider"] as Object), at,
					_config.quiet_step_db if speed < _config.quiet_speed else 0.0)
	if walk["climbed"] >= _config.ladder_stride:
		walk["climbed"] = 0.0
		if _on_ladder(at):
			Sfx.at(self, &"step_ladder", at + Vector3.UP)


# What a player with feet at `feet` stands on, or {}.
func _ground(feet: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3.UP * PROBE_UP,
			feet + Vector3.DOWN * PROBE_DOWN, PhysicsLayers.WORLD | PhysicsLayers.ICE_WALK | PhysicsLayers.SPECIMEN))


func _on_ladder(feet: Vector3) -> bool:
	var probe: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	probe.position = feet + Vector3.UP * 0.9
	probe.collision_mask = PhysicsLayers.LADDER
	probe.collide_with_areas = true
	probe.collide_with_bodies = false
	return not get_world_3d().direct_space_state.intersect_point(probe, 1).is_empty()
