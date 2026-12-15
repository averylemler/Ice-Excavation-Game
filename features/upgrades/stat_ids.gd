class_name StatIds
## Names of every stat that upgrades can change. Use these, never raw strings.
## Must NOT contain logic.

const BRUSH_RADIUS: StringName = &"brush_radius"
const ROUGHNESS: StringName = &"roughness"
const SWING_COOLDOWN: StringName = &"swing_cooldown"
const REACH: StringName = &"reach"
const SPECIMEN_IMPACT: StringName = &"specimen_impact"
## Fraction of the chip radius (around its centre) that can damage a specimen.
const DAMAGE_CORE: StringName = &"damage_core"
const PACK_CAPACITY: StringName = &"pack_capacity"
## Dollars per litre when selling.
const SELL_PRICE: StringName = &"sell_price"
## 1 when the team owns the Water Canister: heat tools keep their melt water.
const WATER_CANISTER: StringName = &"water_canister"
## How fast deep cold drains your warmth (1 = no jacket). See ColdMeter.
const COLD_DRAIN: StringName = &"cold_drain"
## Support beams the team can stand up (0 = none until Support Beams is bought).
const SUPPORT_BEAMS: StringName = &"support_beams"
## Headlamp level the team owns (0 = none). See Headlamp.
const HEADLAMP: StringName = &"headlamp"
