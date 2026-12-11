extends TestCase
## The headlamp: off at the surface, a faint glow deep down, and a beam that
## reaches further with each lamp upgrade. Builds pit 4242.

var level: Node3D = null
var hazards: PitSiteHazards = null
var console: CheatConsole = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	hazards = level.get_node("Hazards") as PitSiteHazards
	console = level.get_node("%CheatConsole") as CheatConsole
	await wait_for_loading_screen(level)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func test_lamp_levels_and_depth() -> void:
	var lamp: Headlamp = hazards.headlamp
	check(lamp.is_inside_tree(), "the lamp sits on the player's camera")
	check_eq(lamp.level(), 0, "no lamp to start")
	await tree.create_timer(lamp.config.fade_seconds + 0.2).timeout
	var glow: OmniLight3D = lamp.get_node("Glow") as OmniLight3D
	var beam: SpotLight3D = lamp.get_node("Beam") as SpotLight3D
	check(not glow.visible and not beam.visible, "no lights on the surface")
	console.execute("cave_goto 3")
	await tree.create_timer(lamp.config.fade_seconds + 0.2).timeout
	check(lamp.depth() > lamp.config.on_below, "deep down (%.1f m)" % lamp.depth())
	check(glow.visible and glow.light_energy > 0.0, "a faint glow deep down")
	check(not beam.visible, "no beam without a lamp")
	GameSession.upgrades.host_unlock(&"headlamp_1")
	await wait_frames(2)
	check_eq(lamp.level(), 1, "Headlamp bought")
	check(beam.visible, "the beam is on")
	check_near(beam.spot_range, lamp.config.lamp_ranges[0], 0.01, "Headlamp range")
	GameSession.upgrades.host_unlock(&"headlamp_2")
	await wait_frames(2)
	check_eq(lamp.level(), 2, "Miner's Lamp bought")
	check(beam.spot_range > lamp.config.lamp_ranges[0], "the Miner's Lamp reaches further")
	console.execute("lamp 0")
	await wait_frames(2)
	check(not beam.visible, "cheat: lamp off")
	console.execute("lamp auto")
	check_eq(lamp.level(), 2, "cheat: back to the team's lamp")
