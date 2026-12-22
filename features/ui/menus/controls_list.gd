class_name ControlsList
extends GridContainer
## Every control in the game as keycap + what it does (Avery: "a separate
## menu in the settings that has all controls"). Keys are read from the Input
## Map, so a rebound key shows correctly. Used by Settings > Controls and the
## F1 card. READ-ONLY.

## {action or "" for a fixed key, fixed key text, what it does}.
const ROWS: Array[Array] = [
	[&"", "W A S D", "Walk"],
	[&"", "Mouse", "Look around"],
	[&"jump", "", "Jump (hold at a ledge to climb out)"],
	[&"sprint", "", "Run"],
	[&"crouch", "", "Crouch (get close to a find)"],
	[&"use_tool", "", "Chip the ice with your tool (saws: hold and drag to draw a cut line)"],
	[&"", "Wheel / 1-9", "Change tool"],
	[&"interact", "", "Use, sell, open, climb"],
	[&"build_menu", "", "Build menu: pick anything to build, its blueprint follows the mouse"],
	[&"assign_role", "", "On a bear: open the bear list. On a hopper: rename it. On the ice: mark a dig spot for a digger bear"],
	[&"scan", "", "Find Scanner: buried finds glow"],
	[&"tether", "", "Rescue tether: pulled up to camp"],
	[&"dig_menu", "", "Pit menu: layers, letters, co-op, settings"],
	[&"place_ladder", "", "Quick build: ladder"],
	[&"place_machine", "", "Quick build: ice compactor"],
	[&"place_rope", "", "Quick build: rappel rope"],
	[&"place_robot", "", "Quick build: Ice Robot (or pick one up)"],
	[&"place_hopper", "", "Quick build: Hopper blueprint"],
	[&"place_block_compactor", "", "Quick build: Block Compactor blueprint"],
	[&"", "Left click", "While building: place the blueprint, then E on it fills it with ice (belts: start on a machine, click each bend, end on a machine)"],
	[&"", "Esc / Right click", "While building: stop"],
	[&"cancel_blueprint", "", "On a blueprint: cancel it (money and ice back). On a belt, robot, hole cover or bridge: take it down"],
	[&"toggle_mouse", "", "Free the mouse / close a menu"],
	[&"show_controls", "", "Show this list"],
	[&"debug_overlay", "", "Debug overlay"],
	[&"debug_console", "", "Cheat console"],
]


func _ready() -> void:
	columns = 2
	add_theme_constant_override("h_separation", 14)
	add_theme_constant_override("v_separation", 6)
	var style: UiStyleConfig = UiStyle.config()
	for row: Array in ROWS:
		var action: StringName = row[0]
		var fixed: String = row[1]
		var what_text: String = row[2]
		var key: String = fixed if action == &"" else UiStyle.key_name(action)
		var holder: HBoxContainer = HBoxContainer.new()
		holder.alignment = BoxContainer.ALIGNMENT_END
		holder.add_child(UiStyle.keycap(key, style.small_size))
		add_child(holder)
		var what: Label = UiStyle.new_label(what_text, style.small_size + 1, style.white)
		what.add_theme_constant_override("outline_size", 0)
		add_child(what)


## The key text and description of every row (tests).
static func describe() -> PackedStringArray:
	var lines: PackedStringArray = []
	for row: Array in ROWS:
		var action: StringName = row[0]
		var fixed: String = row[1]
		lines.append("%s: %s" % [fixed if action == &"" else UiStyle.key_name(action), row[2]])
	return lines
