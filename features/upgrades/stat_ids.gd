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
## How fast digging bears bore their sector (1 = normal). See WorkerService.
const BEAR_DIG_SPEED: StringName = &"bear_dig_speed"
## Litres a hauling bear carries per trip (base WorkerConfig.haul_litres).
const BEAR_HAUL: StringName = &"bear_haul"
## Price of the next bear hire (1 = normal). See WorkerService.next_cost().
const BEAR_HIRE_COST: StringName = &"bear_hire_cost"
## Each bear's daily wage (1 = normal). See WorkerService.wage().
const BEAR_WAGE: StringName = &"bear_wage"
## How fast Ice Robots bore (1 = normal). See RobotService.
const ROBOT_DIG_SPEED: StringName = &"robot_dig_speed"
## Block Compactor price multiplier (base AutomationConfig.block_value_multiplier).
const BLOCK_PRICE: StringName = &"block_price"
## Ice Bearville needs per building (1 = normal). See VillageService.needed().
const BUILD_COST: StringName = &"build_cost"
## Money the owl pays for a freed find (1 = normal). See SpecimenService.
const FIND_BONUS: StringName = &"find_bonus"
