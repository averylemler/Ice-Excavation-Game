class_name PitSiteSurvival
extends Node
## Wires dying and sleeping into the pit level (Avery: nights without a
## jacket and collapsing ice can kill you, the game is then over and you go
## back to the most recent save; you can sleep through the night in the
## tent). Makes the SleepService (under Services, so its RPC path is the
## same on every PC), the sleeping bag in the tent, the sleep screen, the
## local player's PlayerDeath and the game-over screen, and connects the
## killers to it: ColdMeter.froze_to_death and CaveInService.caught.
## Alone, death pauses the game and "Load last save" reloads the level from
## the save file; in co-op the dead player wakes up at camp.
## Owned by levels/pit_site.gd. Must NOT contain gameplay rules.

## Emitted when the sleep screen or the game-over screen opens or closes
## (the level pauses player input).
signal menu_toggled(is_open: bool)

const CONFIG: SurvivalConfig = preload("res://data/survival/survival_config.tres")

var sleep: SleepService = SleepService.new()
var bag: SleepingBag = SleepingBag.new()
var sleep_view: SleepView = SleepView.new()
var death: PlayerDeath = PlayerDeath.new()
var game_over: GameOverScreen = GameOverScreen.new()

var _player: PlayerController = null
var _hazards: PitSiteHazards = null
var _camp: Node3D = null


## Makes everything. `camp_props` is the tent's node (the bag lies in it),
## `camp` where a co-op player wakes up. Call after the hazards and the
## day and night clock are set up.
func setup(services: Node, camp_props: Node3D, camp: Node3D, hazards: PitSiteHazards,
		show_message: Callable) -> void:
	name = "Survival"
	_hazards = hazards
	_camp = camp
	sleep.name = "SleepService"
	sleep.config = CONFIG
	services.add_child(sleep)
	sleep.setup(GameSession.day_night)
	GameSession.sleep = sleep
	camp_props.add_child(bag)
	bag.build(CONFIG)
	bag.position = CONFIG.bag_spot
	bag.rotation_degrees.y = CONFIG.bag_degrees
	sleep_view.name = "SleepView"
	add_child(sleep_view)
	sleep_view.bind(sleep, bag, CONFIG)
	sleep_view.message.connect(show_message)
	sleep_view.woke.connect(func(_day: int) -> void:
		hazards.cold.set_warmth(hazards.cold.config.max_warmth))
	sleep_view.toggled.connect(func(_on: bool) -> void: menu_toggled.emit(menu_open()))
	death.name = "Death"
	add_child(death)
	death.died.connect(_on_died)
	game_over.name = "GameOver"
	add_child(game_over)
	game_over.load_pressed.connect(_load_last_save)
	game_over.title_pressed.connect(_quit_to_title)
	game_over.wake_pressed.connect(_wake_at_camp)
	hazards.cold.set_night(GameSession.day_night, bag)
	hazards.cold.froze_to_death.connect(func() -> void: death.die(&"cold"))
	hazards.cave_ins.falling.connect(func(_spot: Vector3, trapped: PackedInt32Array) -> void:
		if trapped.has(Net.local_peer_id()) and is_instance_valid(_player) and not death.dead:
			_player.pinned = true  # too late to run: watch it come down
			var ice: CaveInConfig = hazards.cave_ins.config
			game_over.black_out(ice.fall_seconds - ice.blackout_seconds, ice.blackout_seconds))
	hazards.cave_ins.caught.connect(func(peer_id: int, cause: StringName) -> void:
		if peer_id == Net.local_peer_id():
			death.die(cause))


## The local player spawned.
func set_player(player: PlayerController) -> void:
	_player = player


## True while the sleep screen or the game-over screen is up.
func menu_open() -> bool:
	return sleep_view.is_open() or death.dead


## Debug panel "Survival" and the cheats.
func register_debug(overlay: DebugOverlay, console: CheatConsole) -> void:
	overlay.register_panel("Survival", func() -> PackedStringArray:
		var lines: PackedStringArray = death.debug_lines()
		lines.append_array(sleep.debug_lines())
		return lines)
	SurvivalCheats.register(console, death, sleep, sleep_view)


func _on_died(cause: StringName, alone: bool) -> void:
	if sleep.is_asleep():
		sleep.request_sleep(false)
	menu_toggled.emit(true)
	game_over.open(PlayerDeath.title_for(cause), PlayerDeath.tip_for(cause), alone, SaveService.has_save(),
			CONFIG.death_color, CONFIG.death_fade_seconds)
	if alone:
		get_tree().paused = true  # the world stops behind the card


# Alone: reload the level, which loads the save file (or starts a new pit of
# the same size when there is none).
func _load_last_save() -> void:
	get_tree().paused = false
	if not SaveService.has_save() and GameSession.pit != null:
		PitLaunch.new_pit_size = GameSession.pit.size
	get_tree().change_scene_to_file(PitLaunch.PIT_SCENE)


# Alone: back to the title screen without saving (saves are held).
func _quit_to_title() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(PitLaunch.TITLE_SCENE)


# Co-op: up again at camp, warm.
func _wake_at_camp() -> void:
	game_over.close()
	death.revive()
	if _player != null and is_instance_valid(_player):
		_player.teleport_to(_camp.global_position)
	_hazards.cold.set_warmth(_hazards.cold.config.max_warmth)
	menu_toggled.emit(menu_open())
