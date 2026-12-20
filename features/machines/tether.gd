class_name Tether
extends Node
## The rescue tether (Avery's roadmap: "a tether so you can easily be pulled
## back up"). On the local player: press T in the pit and the camp winch pulls
## you straight up out of the ice, then onto the camp deck. Unlocked by the
## shop upgrade in MachineConfig.tether_upgrade (team-wide).
## Moves only the local player (player movement is each player's own, synced
## by the player node); changes no game state.
## For quick trips both ways see features/rappel/ (rappel hooks).

## Something to tell the player (no tether yet, already near the top...).
signal message(text: String)

var _machines: MachineService = null
var _player: PlayerController = null
var _deck: Node3D = null
var _surface_y: float = 0.0
var _pulling: bool = false


## Wires the tether to the player. deck = where to land; surface_y = world
## height of the ice surface.
func bind(machines: MachineService, player: PlayerController, deck: Node3D, surface_y: float) -> void:
	_machines = machines
	_player = player
	_deck = deck
	_surface_y = surface_y


## True while the winch is pulling.
func is_pulling() -> bool:
	return _pulling


## Starts pulling the player up, if the team owns the tether and they are in the pit.
func pull() -> void:
	if _pulling or _player == null:
		return
	if not GameSession.upgrades.is_owned(_machines.config.tether_upgrade):
		message.emit("You need a Rescue Tether (shop) to be pulled up.")
		return
	if _player.global_position.y > _surface_y - _machines.config.tether_min_depth:
		message.emit("You're near the top already: just climb out.")
		return
	_pulling = true
	_player.noclip = true  # the rope goes straight up, through overhangs too
	_player.input_enabled = false  # (keeps the mouse captured, unlike set_input_enabled)
	message.emit("Hold on! The winch is pulling you up.")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.TETHER) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pull()


func _physics_process(delta: float) -> void:
	if not _pulling:
		return
	var target_y: float = _surface_y + 0.5
	_player.global_position.y = minf(target_y, _player.global_position.y
			+ GameSession.upgrades.get_stat(StatIds.TETHER_SPEED, _machines.config.tether_speed) * delta)
	if _player.global_position.y >= target_y:
		_pulling = false
		_player.noclip = false
		_player.input_enabled = true
		_player.teleport_to(_deck.global_position)
