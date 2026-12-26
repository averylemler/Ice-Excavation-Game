class_name PitSiteAudio
extends Node3D
## Wires sound into the pit level (features/audio): makes the listeners for
## digging, steps, camp events, machines, bears, menus and the air, the
## "Sound" debug panel and the cheats. Owned by levels/pit_site.gd.
## Must NOT contain gameplay rules.

var loops: SoundLoops = SoundLoops.new()
var digging: DigSounds = DigSounds.new()
var steps: Footsteps = Footsteps.new()
var camp: CampSounds = CampSounds.new()
var machines: MachineSounds = MachineSounds.new()
var bears: BearSounds = BearSounds.new()
var air: Ambience = Ambience.new()
var menus: InterfaceSounds = InterfaceSounds.new()


## Makes everything. Call once every service is registered in GameSession.
func setup(terrain: PitTerrain, players: Node, camp_props: Node3D, stand: Node3D, town: Node3D, scanner: Scanner,
		cold_cases: ColdCaseService, hazards: PitSiteHazards, survival: PitSiteSurvival) -> void:
	name = "Audio"
	air.bind(loops, town, hazards.cold.sheltered)
	for node: Node in [loops, digging, steps, camp, machines, bears, air, menus]:
		add_child(node)
	digging.bind(GameSession.ice, GameSession.specimen, loops, players)
	steps.bind(players, terrain)
	camp.bind(stand, scanner, cold_cases)
	survival.death.died.connect(camp.on_died)
	machines.bind(loops, camp_props.find_child("HeaterLight", true, false) as Node3D)


## The local player spawned (after PitPlayerGear gave them their tether).
func set_player(player: PlayerController) -> void:
	digging.set_player(player)
	machines.set_tether(player.get_node_or_null("Tether") as Tether)


## The "Sound" debug panel and the cheats.
func register_debug(overlay: DebugOverlay, console: CheatConsole) -> void:
	overlay.register_panel("Sound", func() -> PackedStringArray:
		var lines: PackedStringArray = air.debug_lines()
		lines.append("loops: %s" % ", ".join(PackedStringArray(loops.playing())))
		lines.append("bears in earshot: %d" % bears.heard())
		lines.append_array(machines.debug_lines())
		return lines)
	AudioCheats.register(console, self, loops)
