class_name BalanceWorld
extends RefCounted
## The game's own numbers for the balance scorecard, read from the same data
## files the game uses, plus two things measured with the real ice code:
## litres per chip for every tool, and litres of ice hugging every find.
## Shared by every simulated player. Must NOT change any game resource
## or hold a player's state.

const UPGRADE_DIRS: PackedStringArray = ["res://data/upgrades", "res://data/upgrades/pit",
	"res://data/upgrades/automation", "res://data/upgrades/building"]
const CHIPS_MEASURED: int = 60
## Thickness (m) of the ice round a find that is chipped off carefully.
const HUG: float = 0.1
const HUG_SAMPLES: int = 1500

var pit: PitConfig = (load("res://data/pit/pit_config.tres") as PitConfig).duplicate() as PitConfig
var ice: IceConfig = load("res://data/ice_config.tres") as IceConfig
var economy: EconomyConfig = load("res://data/economy.tres") as EconomyConfig
var pack: InventoryConfig = load("res://data/inventory_config.tres") as InventoryConfig
var player: PlayerConfig = load("res://data/player_config.tres") as PlayerConfig
var machines: MachineConfig = load("res://data/pit/machine_config.tres") as MachineConfig
var rappel: RappelConfig = load("res://data/pit/rappel_config.tres") as RappelConfig
var automation: AutomationConfig = load("res://data/automation/automation_config.tres") as AutomationConfig
var workers: WorkerConfig = load("res://data/workers/worker_config.tres") as WorkerConfig
var village: VillageConfig = load("res://data/village/village_config.tres") as VillageConfig
var clock: DayNightConfig = load("res://data/daynight/day_night_config.tres") as DayNightConfig
var cold: ColdConfig = load("res://data/cold/cold_config.tres") as ColdConfig
var saws: SawConfig = load("res://data/sawing/saw_config.tres") as SawConfig
var safety: ToolSafetyConfig = load(ToolSafetyConfig.PATH) as ToolSafetyConfig
var scanner: ScannerConfig = load("res://data/scanner/scanner_config.tres") as ScannerConfig
var assumed: BalanceConfig = load("res://data/balance/balance_config.tres") as BalanceConfig

## Shop upgrades by id (hidden cave upgrades left out).
var upgrades: Dictionary[StringName, UpgradeDefinition] = {}
## Digging tools in ladder order, then heat tools.
var tools: Array[ToolDefinition] = []
## Tool id -> litres one chip removes (saws: litres per second).
var chip_litres: Dictionary[StringName, float] = {}
## Find id -> litres of ice within HUG of it.
var hug_litres: Dictionary[StringName, float] = {}
## Find id -> litres of the find itself.
var body_litres: Dictionary[StringName, float] = {}
var cases: Array[ColdCaseDefinition] = []


## Loads the shop and measures chips and finds. `host` only holds nodes while measuring.
func setup(host: Node) -> void:
	pit.use_size(pit.default_size)
	for dir: String in UPGRADE_DIRS:
		for res: Resource in ResourceCatalog.load_all(dir):
			var def: UpgradeDefinition = res as UpgradeDefinition
			if def != null and not def.hidden:
				upgrades[def.id] = def
	for res: Resource in ResourceCatalog.load_all("res://data/cold_cases"):
		if res is ColdCaseDefinition:
			cases.append(res as ColdCaseDefinition)
	tools = ToolCatalog.get_all()
	for tool: ToolDefinition in tools:
		chip_litres[tool.id] = saw_litres_per_second(tool) if tool.cuts_lines() else measure_chip(tool)
	var kinds: Dictionary[StringName, SpecimenDefinition] = PitFindPlan.all_kinds(pit)
	for id: StringName in kinds:
		_measure_find(kinds[id], host)


## Litres one chip of `tool` removes, digging a pit floor the way a player
## does, with the pit's own ice (PitVolume). Average over CHIPS_MEASURED chips.
func measure_chip(tool: ToolDefinition) -> float:
	var volume: PitVolume = PitVolume.new()
	volume.setup(pit)
	var radius: float = maxf(tool.brush_radius, pit.cell_size * ice.min_chip_radius_cells)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	# An area that takes a few layers of chips, so most land on dug ice.
	var half: float = maxf(radius * 3.0, 0.15)
	var middle: Vector2 = pit.camp_center + Vector2(0.0, 10.0)
	var total: float = 0.0
	for i: int in CHIPS_MEASURED:
		var x: float = middle.x + rng.randf_range(-half, half)
		var z: float = middle.y + rng.randf_range(-half, half)
		var y: float = volume.surface_y + 0.1
		while y > 1.0 and volume.sample(Vector3(x, y, z)) > 0.0:
			y -= pit.cell_size * 0.25
		var depth: float = radius * tool.bite_depth_ratio + tool.beam_length * 0.5
		var op: CarveOp = CarveOp.create(Vector3(x, y - depth, z), radius, tool.roughness, i + 1)
		op.length = tool.beam_length
		op.axis = Vector3.DOWN
		op.blend = radius * ice.carve_blend_ratio
		op.smooth_passes = ice.carve_smooth_passes
		total += volume.carve(op, ice.loose_piece_max_litres, ice.loose_search_margin_cells).total_litres()
	return total / CHIPS_MEASURED


## Share of its normal litres `tool` clears in `layer`'s ice
## (PitLayer.hardness, applied the way IceService and SawService do).
func hardness_share(tool: ToolDefinition, layer: int) -> float:
	var hardness: float = pit.layers[layer].hardness
	if tool.cuts_lines():
		var drawn: float = 1.0 / assumed.saw_draw_speed
		return (1.0 / tool.saw_speed + drawn) / (hardness / tool.saw_speed + drawn)
	var size: float = IceTerrain.chip_scale(hardness)
	var least: float = pit.cell_size * ice.min_chip_radius_cells
	return _chip_volume(maxf(tool.brush_radius * size, least), tool.beam_length * size) \
			/ _chip_volume(maxf(tool.brush_radius, least), tool.beam_length)


## Litres per second a saw frees when a player saws a grid of square blocks
## as wide as the saw is deep. Worked out, not measured: each block costs two
## sides of line, drawn and then cut.
func saw_litres_per_second(tool: ToolDefinition) -> float:
	var side: float = tool.saw_depth
	var seconds: float = side * 2.0 * (1.0 / tool.saw_speed + 1.0 / assumed.saw_draw_speed)
	return side * side * side * 1000.0 / seconds


## Radius (m) of the pit's rim at the surface.
func rim_radius() -> float:
	return sqrt(PitOutline.area(pit) / PI)


## Metres down to the top of layer `index`.
func layer_top_depth(index: int) -> float:
	return pit.depth() - pit.layer_top(index)


## The layer `depth` metres down.
func layer_at(depth: float) -> int:
	return pit.layer_index_at(pit.depth() - depth)


func _chip_volume(radius: float, beam: float) -> float:
	return radius * radius * (radius * 4.0 / 3.0 + beam)


func _measure_find(def: SpecimenDefinition, host: Node) -> void:
	var node: Node3D = def.scene.instantiate() as Node3D
	host.add_child(node)
	var shape: SpecimenShape = SpecimenShape.new()
	shape.build_from(node)
	var box: AABB = AABB()
	for i: int in shape.part_count():
		var b: Vector4 = shape.part_bounds(i)
		var part: AABB = AABB(Vector3(b.x, b.y, b.z) - Vector3.ONE * b.w, Vector3.ONE * b.w * 2.0)
		box = part if i == 0 else box.merge(part)
	var limit: Vector3 = def.block_size * 0.5 + Vector3.ONE * HUG
	box = box.grow(HUG).intersection(AABB(box.get_center() - limit, limit * 2.0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var hug: int = 0
	var body: int = 0
	for i: int in HUG_SAMPLES:
		var d: float = shape.distance(box.position + box.size * Vector3(rng.randf(), rng.randf(), rng.randf()))
		if d <= 0.0:
			body += 1
		elif d < HUG:
			hug += 1
	var litres: float = box.get_volume() * 1000.0 / HUG_SAMPLES
	hug_litres[def.id] = hug * litres
	body_litres[def.id] = body * litres
	host.remove_child(node)
	node.free()
