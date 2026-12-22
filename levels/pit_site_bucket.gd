class_name PitSiteBucket
extends Node
## Wires the bucket lift's rope to the pit: where the rope hangs (from
## MachineConfig.lift_from_camp) and how deep the bucket goes (the ice below
## the rope, read again whenever ice near it is dug). Same on every PC.
## Added by levels/pit_site.gd.
## Must NOT contain gameplay rules; the lift itself lives in MachineService.

var _machines: MachineService = null
var _view: MachineView = null
var _terrain: PitTerrain = null
var _pit: PitService = null


## Binds the lift's service and view to the pit's ice and shows the rope.
func setup(machines: MachineService, view: MachineView, terrain: PitTerrain, pit: PitService) -> void:
	_machines = machines
	_view = view
	_terrain = terrain
	_pit = pit
	_terrain.ice_changed.connect(_on_ice_changed)
	_machines.lift_world = _lift_world()
	_view.bind(_machines, _machines.lift_world)


## Reads the ice below the lift's rope and sets the bucket's floor (after a pit is built).
func update_floor() -> void:
	var lift: Vector2 = _lift_spot()
	var floor_y: float = _terrain.floor_height(lift.x, lift.y, _terrain.surface_y())
	var world_y: float = _terrain.to_global(Vector3(lift.x, maxf(floor_y, 0.0), lift.y)).y
	_machines.bucket_depth = -world_y
	_view.set_bucket_floor(world_y)


# Pit-space (x, z) of the bucket lift's rope.
func _lift_spot() -> Vector2:
	return _pit.config.camp_center + _machines.config.lift_from_camp


# On the ice's surface. Its height is the machines' (the ice isn't built yet
# when the level sets the lift up: BUGS B-048).
func _lift_world() -> Vector3:
	var lift: Vector2 = _lift_spot()
	var at: Vector3 = _terrain.to_global(Vector3(lift.x, 0.0, lift.y))
	return Vector3(at.x, _machines.surface_world_y, at.z)


func _on_ice_changed(area: AABB) -> void:
	var lift: Vector2 = _lift_spot()
	if lift.x >= area.position.x - 0.5 and lift.x <= area.end.x + 0.5 \
			and lift.y >= area.position.z - 0.5 and lift.y <= area.end.z + 0.5:
		update_floor()
