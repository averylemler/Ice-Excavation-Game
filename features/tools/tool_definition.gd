class_name ToolDefinition
extends Resource
## Static data for one tool. One .tres per tool in data/tools/.
## Change how a tool feels by editing its .tres, never the code.
## Must NOT contain logic beyond packing its stats.

@export var id: StringName = &""
@export var display_name: String = ""
## Position in the tool ladder (1 = toothpick). Sorts the tool bar and
## decides which tool is "best" to hold after buying or loading.
@export var tier: int = 1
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
@export_group("Feel")
## Pitch of the hit sound (bigger tools = lower).
@export var hit_pitch: float = 1.0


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
