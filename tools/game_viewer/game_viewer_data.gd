class_name GameViewerData
extends RefCounted
## Reads the game's data files for the game viewer page and works out the
## numbers that compare them: which layer an upgrade's price belongs to, and
## how many full packs of ice pay for it. Loads the same .tres files the game
## loads, so the page can't drift from the game.
## Must NOT change any of them, and must NOT judge them (GameViewerChecks does).

const UPGRADES_DIR: String = "res://data/upgrades"
const FINDS_DIR: String = "res://data/specimens"
const CASES_DIR: String = "res://data/cold_cases"
const RUMORS_DIR: String = "res://data/rumors"

var pit: PitConfig = load("res://data/pit/pit_config.tres") as PitConfig
var economy: EconomyConfig = load("res://data/economy.tres") as EconomyConfig
var inventory: InventoryConfig = load("res://data/inventory_config.tres") as InventoryConfig
var tree_config: TechTreeConfig = load("res://data/tech_tree/tech_tree_config.tres") as TechTreeConfig
var milestones: MilestoneConfig = load("res://data/milestones/milestone_config.tres") as MilestoneConfig
var automation: AutomationConfig = load("res://data/automation/automation_config.tres") as AutomationConfig
var workers: WorkerConfig = load("res://data/workers/worker_config.tres") as WorkerConfig
var village: VillageConfig = load("res://data/village/village_config.tres") as VillageConfig
var tools: Array[ToolDefinition] = []
var upgrades: Array[UpgradeDefinition] = []
var finds: Array[SpecimenDefinition] = []
var cases: Array[ColdCaseDefinition] = []
var rumors: Array[RumorLetter] = []

var _by_id: Dictionary[StringName, UpgradeDefinition] = {}


func _init() -> void:
	tools = ToolCatalog.get_all()
	tools.append_array(ToolCatalog.get_coming_later())
	for res: Resource in _load_tree(UPGRADES_DIR):
		upgrades.append(res as UpgradeDefinition)
	upgrades.sort_custom(func(a: UpgradeDefinition, b: UpgradeDefinition) -> bool:
		return a.cost < b.cost or (a.cost == b.cost and String(a.id) < String(b.id)))
	for def: UpgradeDefinition in upgrades:
		_by_id[def.id] = def
	for res: Resource in ResourceCatalog.load_all(FINDS_DIR):
		finds.append(res as SpecimenDefinition)
	finds.sort_custom(func(a: SpecimenDefinition, b: SpecimenDefinition) -> bool:
		return a.base_bonus < b.base_bonus or (a.base_bonus == b.base_bonus and String(a.id) < String(b.id)))
	for res: Resource in ResourceCatalog.load_all(CASES_DIR):
		cases.append(res as ColdCaseDefinition)
	for res: Resource in ResourceCatalog.load_all(RUMORS_DIR):
		rumors.append(res as RumorLetter)


## Everything the page shows, ready for JSON.
func collect() -> Dictionary:
	return {
		"price_per_litre": economy.price_per_litre,
		"lbs_per_litre": IceWeight.lbs(1.0),
		"base_pack": inventory.base_pack_capacity,
		"max_kind_share": pit.max_kind_share,
		"layers": _layer_rows(),
		"milestones": _milestone_rows(),
		"tools": tools.map(_tool_row),
		"categories": tree_config.categories.map(_category_row),
		"upgrades": upgrades.map(_upgrade_row),
		"finds": finds.map(_find_row),
		"cases": cases.map(_case_row),
		"other_prices": _other_prices(),
	}


## The upgrade with this id, or null.
func upgrade(id: StringName) -> UpgradeDefinition:
	return _by_id.get(id, null)


## Metres below the surface where layer `index` starts.
func layer_top(index: int) -> float:
	var top: float = 0.0
	for i: int in index:
		top += pit.layers[i].thickness
	return top


## Index of the layer `depth` metres down.
func layer_at(depth: float) -> int:
	for i: int in range(pit.layers.size() - 1, 0, -1):
		if depth >= layer_top(i):
			return i
	return 0


## The layer an upgrade's depth lock opens in, or -1 without a lock. Locks sit
## within `slack` metres of a layer's top, so that much is added first.
func lock_layer(def: UpgradeDefinition, slack: float = 0.1) -> int:
	return layer_at(def.min_depth + slack) if def.min_depth > 0.0 else -1


## The deepest layer the digging tools cheaper than `cost` can cut: where a
## player who can just afford `cost` is working.
func price_layer(cost: int) -> int:
	var tier: int = 0
	for tool: ToolDefinition in tools:
		if tool.melts or tool.coming_later:
			continue
		var sold_as: UpgradeDefinition = tool_upgrade(tool.id)
		if tool.starts_owned or (sold_as != null and sold_as.cost < cost):
			tier = maxi(tier, tool.tier)
	var deepest: int = 0
	for i: int in pit.layers.size():
		if pit.layers[i].min_tool_tier <= tier:
			deepest = i
	return deepest


## Litres the pack holds once every pack upgrade cheaper than `cost` is owned.
func pack_at(cost: int) -> float:
	var owned: Array[StatModifier] = []
	for def: UpgradeDefinition in upgrades:
		if not def.hidden and def.cost < cost:
			owned.append_array(def.modifiers)
	var base: Dictionary[StringName, float] = {StatIds.PACK_CAPACITY: inventory.base_pack_capacity}
	return StatBlock.apply(base, owned)[StatIds.PACK_CAPACITY]


## Full packs of ice from `layer` that pay for something costing `cost`, at
## the plain ice price (no price upgrades, finds, bears or robots).
func packs_to_pay(cost: int, layer: int) -> float:
	return cost / (pack_at(cost) * pit.layers[layer].value_multiplier * economy.price_per_litre)


## The shop upgrade that sells this tool, or null.
func tool_upgrade(tool_id: StringName) -> UpgradeDefinition:
	for def: UpgradeDefinition in upgrades:
		if def.unlocks_tool == tool_id:
			return def
	return null


## Layers whose find pool holds this find, shallowest first.
func find_layers(id: StringName) -> Array[int]:
	var out: Array[int] = []
	for i: int in pit.layers.size():
		if pit.layers[i].find_pool.any(func(d: SpecimenDefinition) -> bool: return d.id == id):
			out.append(i)
	return out


## True if a mound near camp can hold this find.
func in_mounds(id: StringName) -> bool:
	return pit.mound_find_pool.any(func(d: SpecimenDefinition) -> bool: return d.id == id)


func _layer_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i: int in pit.layers.size():
		var layer: PitLayer = pit.layers[i]
		rows.append({
			"name": layer.display_name, "top": layer_top(i), "bottom": layer_top(i) + layer.thickness,
			"tier": layer.min_tool_tier, "value": layer.value_multiplier,
			"kinds_per_pit": PitFindPlan.layer_kind_cap(pit, layer),
			"color": "#" + village.layer_colors[mini(i, village.layer_colors.size() - 1)].to_html(false),
		})
	return rows


func _milestone_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i: int in milestones.depths.size():
		rows.append({
			"depth": snappedf(milestones.depths[i], 0.01), "layer": layer_at(milestones.depths[i]),
			"title": milestones.titles[i] if i < milestones.titles.size() else "",
			"unlocks": milestones.unlocks[i] if i < milestones.unlocks.size() else "",
		})
	return rows


func _tool_row(tool: ToolDefinition) -> Dictionary:
	var sold_as: UpgradeDefinition = tool_upgrade(tool.id)
	return {
		"id": tool.id, "name": tool.display_name, "blurb": tool.blurb, "tier": tool.tier, "heat": tool.melts,
		"later": tool.coming_later, "starts": tool.starts_owned, "upgrade": sold_as.id if sold_as != null else &"",
		"radius": tool.brush_radius, "beam": tool.beam_length, "saw": tool.saw_depth, "saw_speed": tool.saw_speed,
		"cooldown": tool.swing_cooldown, "reach": tool.reach, "keeps": tool.pack_share, "safety": tool.find_safety(),
	}


func _category_row(category: TechCategory) -> Dictionary:
	var defs: Array[UpgradeDefinition] = []
	defs.assign(upgrades.filter(func(d: UpgradeDefinition) -> bool: return d.category == category.id and not d.hidden))
	var layout: TechTreeLayout = TechTreeLayout.build(defs, category.branches)
	var cells: Dictionary = {}
	for id: StringName in layout.cells:
		cells[id] = [layout.cells[id].x, layout.cells[id].y]
	return {
		"id": category.id, "name": category.display_name, "blurb": category.blurb, "color": "#" + category.color.to_html(false),
		"cells": cells, "headers": layout.headers, "links": layout.links, "columns": layout.columns, "rows": layout.rows,
	}


func _upgrade_row(def: UpgradeDefinition) -> Dictionary:
	var lock: int = lock_layer(def)
	var fits: int = price_layer(def.cost)
	return {
		"id": def.id, "name": def.display_name, "text": def.description, "cost": def.cost, "requires": def.requires,
		"depth": snappedf(def.min_depth, 0.01), "lock": lock, "fits": fits, "category": def.category, "branch": def.branch, "tool": def.unlocks_tool,
		"cave": def.hidden, "packs": packs_to_pay(def.cost, fits), "pack": pack_at(def.cost),
		"lock_packs": packs_to_pay(def.cost, lock) if lock >= 0 else 0.0,
		"changes": def.modifiers.map(func(m: StatModifier) -> Dictionary: return {"stat": m.stat, "add": m.add, "times": m.multiply}),
	}


func _find_row(def: SpecimenDefinition) -> Dictionary:
	return {
		"id": def.id, "name": def.display_name, "text": def.description, "kind": def.category, "pays": def.base_bonus,
		"size": [def.block_size.x, def.block_size.y, def.block_size.z], "layers": find_layers(def.id), "mounds": in_mounds(def.id), "final": def.is_final,
	}


func _case_row(def: ColdCaseDefinition) -> Dictionary:
	return {"id": def.id, "title": def.title, "story": def.story, "finds": def.find_ids, "reward": def.reward}


# Prices that aren't shop upgrades: [what, amount, how it grows].
func _other_prices() -> Array[Dictionary]:
	var bears: PackedInt64Array = PackedInt64Array()
	for i: int in workers.max_bears:
		bears.append(roundi(workers.hire_cost * pow(workers.cost_growth, i)))
	var machines: PackedInt64Array = PackedInt64Array()
	for i: int in automation.max_machines_per_kind:
		machines.append(automation.machine_first_price + automation.machine_price_step * i)
	return [
		{"name": "Hiring bears, first to last", "steps": bears},
		{"name": "Each conveyor machine of one kind, first to last", "steps": machines},
		{"name": "Conveyor belt, per metre", "steps": [automation.belt_price_per_metre]},
		{"name": "One bear's pay, per day", "steps": [workers.daily_fee]},
	]


func _load_tree(dir: String) -> Array[Resource]:
	var out: Array[Resource] = ResourceCatalog.load_all(dir)
	for entry: String in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			out.append_array(_load_tree(dir.path_join(entry.trim_suffix("/"))))
	return out
