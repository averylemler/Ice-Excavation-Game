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
## Unlocks the Trading Chute (a machine that sells what a belt brings it).
@export var chute_upgrade: StringName = &"trading_chute"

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
## Placing anything (robots, machines, ladders, lampposts, ...) reaches this
## far (m) from your eyes.
@export var place_reach: float = 30.0
## The robot's sign hangs on its tripod with its bottom edge this high (m)
## above where the robot started, clear of the tripod's top, so the frame
## never covers it and it stays up at the surface while the robot digs
## down (Avery).
@export var sign_height: float = 2.3

@export_group("Line machines")
## Shop upgrades that unlock the Belt Splitter, Sorter, Storage Silo and Ice Polisher.
@export var splitter_upgrade: StringName = &"belt_splitter"
@export var sorter_upgrade: StringName = &"ice_sorter"
@export var silo_upgrade: StringName = &"storage_silo"
@export var polisher_upgrade: StringName = &"ice_polisher"
## Litres of ice from your pack that build each one.
@export var splitter_build_litres: float = 100.0
@export var sorter_build_litres: float = 150.0
@export var silo_build_litres: float = 300.0
@export var polisher_build_litres: float = 250.0
## Litres a Belt Splitter or Sorter holds on its way through (room for a few blocks).
@export var pass_litres: float = 600.0
## Litres a Storage Silo holds.
@export var silo_litres: float = 10000.0
## Litres of blocks waiting to be polished before the line into the polisher stops.
@export var polisher_queue_litres: float = 600.0
## Litres of polished blocks an Ice Polisher keeps when nothing takes them away.
@export var polisher_stock_litres: float = 2000.0
## Seconds an Ice Polisher works on one block, which is then worth this many times more.
@export var polish_seconds: float = 6.0
@export var polish_value_multiplier: float = 1.5
## Only blocks made of ice from this pit layer or deeper (0 = the top layer)
## polish into clear ice, the kind sculptures need (Avery). 3 = Blue Ice, 12 m.
@export var clear_min_layer: int = 3
## Clear ice (L) a polisher keeps back for the bear artist while one is at work.
@export var artist_reserve_litres: float = 400.0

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
## Most letters in a hopper's name (it has to fit the sign and the bear list).
@export var hopper_name_max: int = 20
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
## ... that sells for this many times the loose ice's value (Avery: 1.5 to
## start; Production upgrades add to it, StatIds.BLOCK_PRICE).
@export var block_value_multiplier: float = 1.5
## Litres of pressed blocks the compactor keeps for haulers or players; when
## full (and no belt takes blocks to the shop) the hopper's line stops.
@export var compactor_stock_litres: float = 2000.0

@export_group("Building (blueprints)")
## Placing a machine's blueprint costs this much for the first of its kind
## (Hopper, Block Compactor, Trading Chute) ...
@export var machine_first_price: int = 500
## ... and each one after that costs this much more than the one before
## (Avery: $500, $1,500, $2,500, ...).
@export var machine_price_step: int = 1000
## Belts cost this many dollars per metre to place (Avery: $50).
@export var belt_price_per_metre: float = 50.0
## Litres of ice from your pack that build each machine (less than a full
## mid-game pack; you can fill it over several trips).
@export var hopper_build_litres: float = 200.0
@export var compactor_build_litres: float = 200.0
@export var robot_build_litres: float = 30.0
@export var chute_build_litres: float = 150.0
## Litres of ice per metre of belt.
@export var belt_build_litres_per_metre: float = 12.0
## Most of each kind of machine the team can have (built or blueprint).
@export var max_machines_per_kind: int = 10
## Seconds the view takes to rise to a new fill level (looks only).
@export var fill_rise_seconds: float = 0.8
