class_name IceMover
extends RefCounted
## Moves a player's body where there is ice around it. Godot's
## move_and_slide() sweeps the capsule through every ice triangle near it
## 60 to 100 times per tick; in the rough, tight pocket around a find that
## took 5 to 40 ms, 60 times a second (BUGS B-052). This moves in short steps
## and pushes the body out of whatever it touches instead: a few cheap
## overlap checks per tick, against the same collision shapes.
## Away from ice PlayerController still uses move_and_slide().
## Must NOT read input or decide speeds (PlayerController does).

## Contacts read per check (Godot keeps the deepest ones).
const MAX_CONTACTS: int = 24
## Passes over the contacts to find one push that satisfies all of them.
const PUSH_PASSES: int = 6
## Contacts steeper than this are walls, not floor (cosine of 45 degrees,
## the same as CharacterBody3D.floor_max_angle).
const FLOOR_COS: float = 0.7

var config: PlayerConfig = null
## Results of the last move().
var on_floor: bool = false
var on_wall: bool = false
var velocity: Vector3 = Vector3.ZERO
## Debug: overlap checks in the last move, and how long it took (ms).
var checks: int = 0
var last_ms: float = 0.0

var _body: CharacterBody3D = null
var _shape_node: CollisionShape3D = null
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
# Set by _push_out(): the walls met (their normals) and what overlap is left.
var _walls: PackedVector3Array = PackedVector3Array()
var _floor_met: bool = false
var _left_over: float = 0.0


## Moves `body`, whose collision shape is `shape_node`.
func setup(body: CharacterBody3D, shape_node: CollisionShape3D, p_config: PlayerConfig) -> void:
	_body = body
	_shape_node = shape_node
	config = p_config
	_query.exclude = [body.get_rid()]


## True if there is ice close enough to touch during a move of `motion`.
func is_near_ice(motion: Vector3) -> bool:
	_query.shape = _shape_node.shape
	_query.margin = config.ice_near_margin + motion.length()
	_query.collision_mask = PhysicsLayers.ICE_WALK
	_query.transform = Transform3D(Basis.IDENTITY, _body.global_position + _shape_node.position)
	return not _body.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()


## Moves the body for one tick at `p_velocity`, sliding along what it meets.
## `was_on_floor`: also follow the ground down small drops. Read the result
## from velocity, on_floor and on_wall.
func move(p_velocity: Vector3, delta: float, was_on_floor: bool) -> void:
	var t0: int = Time.get_ticks_usec()
	checks = 0
	velocity = p_velocity
	on_floor = false
	on_wall = false
	_query.shape = _shape_node.shape
	_query.margin = config.ice_skin
	_query.collision_mask = _body.collision_mask
	var start: Vector3 = _body.global_position
	var pos: Vector3 = start
	var steps: int = maxi(1, ceili(velocity.length() * delta / config.ice_step))
	for i: int in steps:
		var from: Vector3 = pos
		pos = _push_out(from + velocity * delta / steps)
		if _passed_through(from, pos) or (_left_over > config.ice_max_overlap and not _is_better_than(from)):
			pos = from  # wedged: no way to fit further in, so stay
			velocity = Vector3(0.0, minf(velocity.y, 0.0) if not was_on_floor else 0.0, 0.0)
			on_wall = true
			on_floor = on_floor or was_on_floor
			break
		_take_contacts()
	if was_on_floor and not on_floor and velocity.y <= 0.0:
		var down: Vector3 = _push_out(pos + Vector3.DOWN * config.ice_floor_snap)
		if _floor_met and _left_over <= config.ice_max_overlap and not _passed_through(pos, down):
			pos = down
			on_floor = true
			velocity.y = 0.0
	_body.global_position = pos
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0


# Slides the velocity along the surfaces the last _push_out() met.
func _take_contacts() -> void:
	for normal: Vector3 in _walls:
		if absf(normal.y) < FLOOR_COS:
			on_wall = true
		var into: float = velocity.dot(normal)
		if into < 0.0:
			velocity -= normal * into
	if _floor_met:
		on_floor = true
		velocity.y = maxf(velocity.y, 0.0)


# True if the overlap left after the last push is no deeper than at `from`
# (the body was already stuck there, e.g. ice fell on it: let it work free).
func _is_better_than(from: Vector3) -> bool:
	var now: float = _left_over
	var deepest: float = 0.0
	var pairs: PackedVector3Array = _contacts(from)
	for i: int in range(0, pairs.size(), 2):
		deepest = maxf(deepest, pairs[i].distance_to(pairs[i + 1]) - config.ice_skin)
	return now < deepest


# True if going from `from` to `to` took the middle of the body through a
# surface: being pushed out on the far side of a wall is never right.
func _passed_through(from: Vector3, to: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from + _shape_node.position, to + _shape_node.position, _body.collision_mask, _query.exclude)
	ray.hit_back_faces = false  # coming out of ice is fine
	return not _body.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# `pos` moved out of everything it overlaps. Sets _walls, _floor_met and
# _left_over (the overlap in metres that could not be resolved).
func _push_out(pos: Vector3) -> Vector3:
	_walls.clear()
	_floor_met = false
	_left_over = 0.0
	for attempt: int in config.ice_push_tries:
		var pairs: PackedVector3Array = _contacts(pos)
		var push: Vector3 = Vector3.ZERO
		var deepest: float = 0.0
		var count: int = pairs.size() / 2
		for turn: int in PUSH_PASSES:
			var moved: bool = false
			for i: int in count:
				var out: Vector3 = pairs[i * 2 + 1] - pairs[i * 2]
				var depth: float = out.length()
				if depth < 0.00001:
					continue
				var normal: Vector3 = out / depth
				var is_floor: bool = normal.y >= FLOOR_COS
				if turn == 0:
					deepest = maxf(deepest, depth - config.ice_skin)
					if is_floor:
						_floor_met = true
					elif not _walls.has(normal):
						_walls.append(normal)
				var need: float = depth - config.ice_skin - push.dot(normal)
				if need > 0.0001:
					# Straight up off a floor, so standing on a slope doesn't creep.
					push += Vector3.UP * (need / normal.y) if is_floor else normal * need
					moved = true
			if not moved:
				break
		_left_over = deepest
		if deepest <= 0.0005:
			break
		pos += push
	return pos


# Point pairs (on the body, on the other surface) of everything within
# ice_skin of the body at `pos`.
func _contacts(pos: Vector3) -> PackedVector3Array:
	checks += 1
	_query.transform = Transform3D(Basis.IDENTITY, pos + _shape_node.position)
	var found: Array[Vector3] = _body.get_world_3d().direct_space_state.collide_shape(_query, MAX_CONTACTS)
	return PackedVector3Array(found)
