class_name ToolDefinition
extends Resource
## Static data for one tool. One .tres per tool in data/tools/.
## Change how a tool feels by editing its .tres, never the code.
## Must NOT contain logic beyond packing its stats.

## First-person swing animation of a tool (ToolView). Stored as a number in
## the tool .tres files: 0 stab, 1 swing, 2 power, 3 saw.
enum Motion { STAB, SWING, POWER, SAW }

@export var id: StringName = &""
@export var display_name: String = ""
## Hardness this tool can cut: pit layers need min_tool_tier <= tier. Several
## tools can share a tier (the Hand Saw cuts what the Ice Pick cuts, faster).
@export var tier: int = 1
## Position in the shop's tool ladder (1 = toothpick, heat tools have their
## own count). Sorts the tool bar and decides which tool is "best" to hold.
@export var rank: int = 1
## True for tools every player has from the start. Other tools are unlocked
## by an UpgradeDefinition with unlocks_tool = this id (it holds the price).
@export var starts_owned: bool = false
## Shown in the shop's tech tree as "coming later" only; can't be owned or
## used yet (the laser and other future tools on the roadmap).
@export var coming_later: bool = false
## One line for the tech tree.
@export var blurb: String = ""
## Which first-person model ToolModels builds for it.
@export var model: StringName = &""
@export_group("Chip shape")
## Average chip radius in metres.
@export var brush_radius: float = 0.09
## 0 = smooth ball, 0.5 = very lumpy chip.
@export_range(0.0, 0.8) var roughness: float = 0.35
## How far past the hit point the chip centre sits, as a fraction of the radius.
@export_range(0.0, 1.0) var bite_depth_ratio: float = 0.35
## Beam tools (ice auger, steam/thermal lance, mining laser): the chip is a
## capsule this many metres long, running from the hit into the ice. 0 = a ball.
@export var beam_length: float = 0.0
## Share of each chip's ice that goes into the pack; the rest shatters into
## powder and is lost. 1 for the early tools; less from the Steel Pickaxe on,
## so big late tools don't fill the pack in a few hits (Avery 2026-12-20).
@export_range(0.05, 1.0) var pack_share: float = 1.0
@export_group("Handling")
## Seconds between swings.
@export var swing_cooldown: float = 0.3
## How far the player can reach with it, in metres.
@export var reach: float = 2.2
## Multiplier on specimen damage when this tool hits the specimen.
@export var specimen_impact: float = 1.0
## Only this fraction of the chip radius, around the centre of the hit, can
## damage a specimen. The outer part clears ice right up to it safely.
@export_range(0.05, 1.0) var damage_core_ratio: float = 0.3
@export_group("Heat")
## Heat tools (hair dryer, heat gun) melt a smooth hole instead of chipping.
## They are a side branch of the shop, not a step on the tool ladder: the
## player never switches to one automatically. See DECISIONS "Heat tools".
@export var melts: bool = false
## What melt water is worth, as a fraction of the same ice chipped out.
## Water is only kept with the Water Canister upgrade (StatIds.WATER_CANISTER).
@export_range(0.0, 1.0) var water_value_ratio: float = 0.2
@export_group("Saw")
## Saws (hand saw, chainsaw): > 0 means the tool does not chip. The player
## holds the button and drags to draw a line on the ice, and on release the
## saw cuts a groove this many metres deep along it (features/sawing).
@export var saw_depth: float = 0.0
## Metres of drawn line the saw cuts per second.
@export var saw_speed: float = 0.5
@export_group("Feel")
## Pitch of the hit sound (bigger tools = lower).
@export var hit_pitch: float = 1.0
## Sound of a hit on the ice (id in data/audio/sounds). Empty = no hit sound
## (heat tools and saws).
@export var hit_sound: StringName = &""
## Sound that runs while the tool works (power and heat tools). Empty = none.
@export var motor_sound: StringName = &""
## First-person animation (ToolView). Heat tools always hum.
@export var motion: Motion = Motion.STAB
@export_group("In the hand")
## How the model is held, in degrees: tipped forward (x, -90 = pointing
## straight ahead), turned toward the middle of the screen (y) and rolled
## round its own length (z, -90 = its front looks down or ahead).
@export var held_degrees: Vector3 = Vector3.ZERO
## Where the model's origin sits from the hand, in metres.
@export var held_offset: Vector3 = Vector3.ZERO


## True for saws: they cut drawn lines instead of chipping.
func cuts_lines() -> bool:
	return saw_depth > 0.0


## The model's place in the hand (ToolView).
func held_pose() -> Transform3D:
	var turn: Vector3 = held_degrees * PI / 180.0
	return Transform3D(Basis(Vector3.UP, turn.y) * Basis(Vector3.RIGHT, turn.x) * Basis(Vector3.UP, turn.z), held_offset)


## Rough volume of one chip in cubic metres (ball or capsule, before
## roughness). Used by the ladder check: every tool clears more than the last.
func chip_volume() -> float:
	return PI * brush_radius * brush_radius * (brush_radius * 4.0 / 3.0 + beam_length)


## Short label for the tech tree: how safe the tool is next to a find.
## Thresholds live in data/tools_safety.tres (ToolSafetyConfig).
func find_safety() -> String:
	var limits: ToolSafetyConfig = load(ToolSafetyConfig.PATH) as ToolSafetyConfig
	if specimen_impact <= 0.0:
		return "Never harms finds"
	if specimen_impact <= limits.gentle_max_impact:
		return "Gentle on finds"
	if specimen_impact <= limits.careful_max_impact:
		return "Careful near finds"
	return "Rough on finds"


## Stats that upgrades can modify (see StatIds and StatBlock).
func base_stats() -> Dictionary[StringName, float]:
	return {
		StatIds.BRUSH_RADIUS: brush_radius,
		StatIds.ROUGHNESS: roughness,
		StatIds.SWING_COOLDOWN: swing_cooldown,
		StatIds.REACH: reach,
		StatIds.SPECIMEN_IMPACT: specimen_impact,
		StatIds.DAMAGE_CORE: damage_core_ratio,
	}
