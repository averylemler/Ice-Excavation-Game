class_name MuseumSolids
## What players bump into in the bent halls of the museum (layer WORLD): the
## floors, the walls with their archways, and the round ends. Cut into short
## wedges that fit the curve exactly, so there are no steps or gaps.
## Pure builder: makes nodes under `parent`, holds no state.

const FOUNDATION: float = 0.3
## Longest wedge (m along the hall).
const PIECE: float = 1.6


## The floor and both long walls of `hall`, bent along `bend`.
static func hall(parent: Node3D, hall: HallShell.Hall, bend: HallBend) -> void:
	var a: float = hall.width * 0.5
	var b: float = a + hall.thickness
	var body: StaticBody3D = _body(parent)
	var from: float = hall.start
	var to: float = hall.start + hall.length
	_run(body, bend, Vector2(-b, b), Vector2(from, to), Vector2(-FOUNDATION, 0.0))
	_run(body, bend, Vector2(a, b), Vector2(from, to), Vector2(0.0, hall.height))
	if hall.door_half <= 0.0:
		_run(body, bend, Vector2(-b, -a), Vector2(from, to), Vector2(0.0, hall.height))
		return
	var middle: float = (from + to) * 0.5
	_run(body, bend, Vector2(-b, -a), Vector2(from, middle - hall.door_half), Vector2(0.0, hall.height))
	_run(body, bend, Vector2(-b, -a), Vector2(middle + hall.door_half, to), Vector2(0.0, hall.height))
	_run(body, bend, Vector2(-b, -a), Vector2(middle - hall.door_half, middle + hall.door_half),
			Vector2(hall.door_spring + hall.door_half * 0.6, hall.height))


## The floor and wall of the round end of `hall` at `end` (see HallEnd).
static func round_end(parent: Node3D, hall: HallShell.Hall, end: Transform3D) -> void:
	var a: float = hall.width * 0.5
	var body: StaticBody3D = _body(parent)
	var bend: HallBend = HallBend.round_end(end, a)
	_run(body, bend, Vector2(0.0, hall.thickness), Vector2(0.0, PI * a), Vector2(0.0, hall.height))
	_run(body, bend, Vector2(-a + 0.01, hall.thickness), Vector2(0.0, PI * a), Vector2(-FOUNDATION, 0.0))


# Wedges from `along`.x to `along`.y down the hall, between two x and two y.
static func _run(body: StaticBody3D, bend: HallBend, across: Vector2, along: Vector2, high: Vector2) -> void:
	var count: int = maxi(ceili((along.y - along.x) / PIECE), 1)
	for i: int in count:
		var points: PackedVector3Array = PackedVector3Array()
		for s: float in [lerpf(along.x, along.y, float(i) / count), lerpf(along.x, along.y, float(i + 1) / count)]:
			for x: float in [across.x, across.y]:
				for y: float in [high.x, high.y]:
					points.append(bend.bent(Vector3(x, y, -s)))
		var wedge: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		wedge.points = points
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = wedge
		body.add_child(shape)


static func _body(parent: Node3D) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	parent.add_child(body)
	return body
