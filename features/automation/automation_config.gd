class_name AutomationConfig
extends Resource
## Tunable numbers for pit automation: Ice Robots that bore straight down,
## the Hopper that catches the ice they launch, conveyor belts and the Block
## Compactor. Edit data/automation/automation_config.tres. Must NOT contain logic.

@export_group("Unlocks")
## Shop upgrades (data/upgrades/automation/). Each robot upgrade owned = one more robot.
@export var robot_upgrades: Array[StringName] = [&"ice_robot", &"ice_robot_2", &"ice_robot_3"]
@export var hopper_upgrade: StringName = &"ice_hopper"
## With this upgrade robots carry their own lights and dig at night anywhere.
@export var floodlight_upgrade: StringName = &"robot_floodlights"
@export var line_upgrade: StringName = &"conveyor_line"

@export_group("Ice Robot")
## Radius (m) of the hole a robot bores.
@export var bore_radius: float = 0.7
## Each bite takes the bore this much deeper (m).
@export var bite_depth: float = 0.15
## Bumpiness of the bore wall (0 = smooth).
@export var bore_roughness: float = 0.08
## Litres per second in ice worth 1x. Harder, more valuable layers are slower:
## speed = litres_per_second / value_multiplier ^ hardness_exponent.
@export var litres_per_second: float = 10.0
@export var hardness_exponent: float = 0.5
## Ice left around every find (m): the robot digs around it, never into it,
## so the player still frees the find by hand (Avery).
@export var find_shell: float = 0.3
## The robot stops this far (m) above the ice's underside, so the player
## breaks through to the chamber themselves.
@export var floor_leave: float = 0.4
## Ice a robot holds before it must launch it (or be emptied by hand, E).
@export var bin_capacity: float = 400.0
## Robots keep this far (m) inside the rim and from the camp deck and each other.
@export var rim_margin: float = 0.4
## Placing reaches this far (m) from your eyes.
@export var place_reach: float = 30.0
## The robot's sign hangs on its tripod with its bottom edge this high (m)
## above where the robot started, clear of the tripod's top, so the frame
## never covers it and it stays up at the surface while the robot digs
## down (Avery).
@export var sign_height: float = 2.3

@export_group("Launching")
## A robot throws its ice to the hopper in chunks of up to this many litres,
## at most one chunk per launch_seconds.
@export var chunk_litres: float = 25.0
@export var launch_seconds: float = 1.2
## Flight time (s) = base + this per metre between robot and hopper.
@export var flight_base_seconds: float = 1.2
@export var flight_seconds_per_metre: float = 0.03
## How high (m) the arc rises above the higher end.
@export var arc_height: float = 6.0

@export_group("Hopper")
## Litres the hopper holds. When full, robots stop launching (and digging once their bin is full).
@export var hopper_capacity: float = 2000.0
## The hopper must stand at least this far (m) outside the rim, and at most this far.
@export var yard_min_from_rim: float = 1.0
@export var yard_max_from_rim: float = 30.0

@export_group("Conveyor line")
## Belts the team can place, and each belt's length (m).
@export var max_belts: int = 40
@export var belt_min_length: float = 0.6
@export var belt_max_length: float = 10.0
## Belt ends within this distance (m) join up (placing snaps to them).
@export var snap_distance: float = 1.0
## Ice rides the belts at this speed (m/s).
@export var belt_speed: float = 1.5
## The hopper puts ice on the belt in loads of this many litres, one per release_seconds.
@export var load_litres: float = 40.0
@export var release_seconds: float = 2.0
## The Block Compactor presses this many litres into one block ...
@export var block_litres: float = 200.0
## ... that sells for this many times the loose ice's value.
@export var block_value_multiplier: float = 1.6
## Litres of pressed blocks the compactor keeps for haulers or players; when
## full (and no belt takes blocks to the shop) the hopper's line stops.
@export var compactor_stock_litres: float = 2000.0
