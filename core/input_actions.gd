class_name InputActions
## Names of every input action, so code never types raw strings.
## The actual key bindings live in project.godot (Project > Project Settings > Input Map).
## Must NOT contain logic.

const MOVE_FORWARD: StringName = &"move_forward"
const MOVE_BACK: StringName = &"move_back"
const MOVE_LEFT: StringName = &"move_left"
const MOVE_RIGHT: StringName = &"move_right"
const JUMP: StringName = &"jump"
const SPRINT: StringName = &"sprint"
## Hold Ctrl to crouch (get your eyes close to a find).
const CROUCH: StringName = &"crouch"
const INTERACT: StringName = &"interact"
const USE_TOOL: StringName = &"use_tool"
## Mouse wheel: switch to the next / previous owned tool.
const TOOL_NEXT: StringName = &"tool_next"
const TOOL_PREV: StringName = &"tool_prev"
## Number keys 1-9: hold the tool in that slot of the tool bar.
const TOOL_SLOTS: Array[StringName] = [&"tool_1", &"tool_2", &"tool_3", &"tool_4", &"tool_5",
		&"tool_6", &"tool_7", &"tool_8", &"tool_9"]
const DIG_MENU: StringName = &"dig_menu"
## Open pit: L stands a ladder at your feet, C places the ice compactor.
const PLACE_LADDER: StringName = &"place_ladder"
const PLACE_MACHINE: StringName = &"place_machine"
## Open pit: R scans for finds (Find Scanner), T pulls you up on the tether.
const SCAN: StringName = &"scan"
const TETHER: StringName = &"tether"
## Open pit: H hangs a rappel rope over the edge in front of you (Rappel Hooks).
const PLACE_ROPE: StringName = &"place_rope"
## Open pit: B stands a support beam under an ice roof (Support Beams).
const PLACE_BEAM: StringName = &"place_beam"
const TOGGLE_MOUSE: StringName = &"toggle_mouse"
const DEBUG_OVERLAY: StringName = &"debug_overlay"
const DEBUG_CONSOLE: StringName = &"debug_console"
