class_name PitSiteChamber
extends Node
## Wires the pit's chamber cave (PitChamber) into the pit level: rebuilds it
## for every pit (with that pit's final find), shows it only when the camera
## is deep enough, slows the local player's fall inside it, and passes the
## plaque and rope presses on. Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules (claiming lives in PitService).

var chamber: PitChamber = PitChamber.new()

var _pit: PitService = null
var _terrain: PitTerrain = null
var _player: PlayerController = null


## Adds the chamber under `world` (in pit space, like the terrain).
## show_message: the HUD's message line. way_up: moves the player to camp.
func setup(world: Node3D, pit: PitService, terrain: PitTerrain, rock: Material, show_message: Callable,
		way_up: Callable) -> void:
	name = "ChamberSite"
	_pit = pit
	_terrain = terrain
	chamber.name = "Chamber"
	chamber.rock_material = rock
	world.add_child(chamber)
	pit.pit_started.connect(_on_pit_started)
	pit.final_find_claimed.connect(func(def: SpecimenDefinition, fresh: bool) -> void:
		chamber.set_claimed(true)
		if fresh:
			show_message.call("%s claimed! Bonus %s. The next expedition is ready: Tab > Expedition" % [
				def.display_name, Format.money(def.base_bonus)]))
	chamber.claim_requested.connect(pit.request_claim_final)
	chamber.way_up_requested.connect(way_up)


## The local player (fall speed inside the chamber).
func set_player(player: PlayerController) -> void:
	_player = player


func _on_pit_started(_seed: int, _fresh: bool) -> void:
	chamber.position = _terrain.position  # the level has placed the camp by now
	chamber.build(_pit.config, _pit.final_find)
	chamber.set_claimed(_pit.final_claimed)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		chamber.update_view(_terrain.to_local(camera.global_position))
	if is_instance_valid(_player):
		var inside: bool = chamber.contains(_terrain.to_local(_player.global_position))
		_player.fall_speed_limit = _pit.config.chamber_fall_speed if inside else INF
