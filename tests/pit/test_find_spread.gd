extends TestCase
## Avery's rule for finds across expeditions (PitFindPlan): one pit never holds
## every kind of find, and a player who frees what each pit holds has them
## all after 2 expeditions (3 at most when some are skipped).

const CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")
const SEEDS: int = 12
## Avery's target: 150 regular finds (plus the giant ones, which are not buried).
const TARGET_KINDS: int = 150

var _config: PitConfig = CONFIG


func after_each() -> void:
	CONFIG.use_size(CONFIG.default_size)
	_config = CONFIG


# A copy of the pit config with stand-in kinds (copies of each layer's own
# finds under new ids) added until there are TARGET_KINDS kinds.
func _config_with_150_kinds() -> PitConfig:
	var config: PitConfig = CONFIG.duplicate(true) as PitConfig
	var total: int = PitFindPlan.all_kinds(config).size()
	var n: int = 0
	while total < TARGET_KINDS:
		for layer: PitLayer in config.layers:
			if total >= TARGET_KINDS:
				break
			var original: SpecimenDefinition = layer.find_pool[n % layer.find_pool.size()]
			var copy: SpecimenDefinition = original.duplicate() as SpecimenDefinition
			copy.id = StringName("%s_standin_%d" % [original.id, total])
			layer.find_pool.append(copy)
			total += 1
		n += 1
	return config


# Plays expeditions until every kind is collected; free_share = share of each
# pit's kinds the player frees. Returns the number of expeditions.
func _expeditions_to_finish(size: int, first_seed: int, free_share: float, rng: RandomNumberGenerator) -> int:
	_config.use_size(size)
	var all: Dictionary[StringName, SpecimenDefinition] = PitFindPlan.all_kinds(_config)
	var collected: Dictionary = {}
	for expedition: int in range(1, 9):
		var wanted: PackedStringArray = PackedStringArray()
		for id: StringName in all:
			if not collected.has(id):
				wanted.append(String(id))
		var kinds: Dictionary = {}
		for entry: Dictionary in PitLayout.place(_config, first_seed + expedition * 7919, wanted):
			var id: StringName = (entry["definition"] as SpecimenDefinition).id
			kinds[id] = true
			if rng.randf() < free_share:  # each buried find is freed or missed on its own
				collected[id] = true
		if expedition == 1:
			check(kinds.size() < all.size(), "size %d seed %d: the first pit holds %d of %d kinds, not all" % [
				size, first_seed, kinds.size(), all.size()])
		if collected.size() == all.size():
			return expedition
	return 99


func test_one_pit_never_holds_every_kind_and_two_finish_it() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for size: int in CONFIG.sizes.size():
		var worst: int = 0
		for s: int in SEEDS:
			worst = maxi(worst, _expeditions_to_finish(size, 1000 + s * 31, 1.0, rng))
		check(worst <= 2, "%s pits: everything collected within %d expeditions (want 2)" % [
			CONFIG.sizes[size].display_name, worst])


func test_skipping_some_finds_still_finishes_in_three() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	for size: int in CONFIG.sizes.size():
		var over: int = 0
		var runs: int = SEEDS * 2
		for s: int in runs:
			if _expeditions_to_finish(size, 5000 + s * 17, 0.85, rng) > 3:
				over += 1
		check(over * 10 <= runs, "%s pits, 15 %% of finds skipped: %d of %d runs needed more than 3 expeditions" % [
			CONFIG.sizes[size].display_name, over, runs])


func test_kinds_not_collected_come_first() -> void:
	CONFIG.use_size(CONFIG.default_size)
	var wanted: PackedStringArray = PackedStringArray(["ufo", "frost_dragon", "ice_king", "stone_door"])
	var kinds: Dictionary = {}
	for entry: Dictionary in PitLayout.place(CONFIG, 4242, wanted):
		kinds[String((entry["definition"] as SpecimenDefinition).id)] = true
	for id: String in wanted:
		check(kinds.has(id), "%s (not collected yet) is buried in the new pit" % id)


func test_150_kinds_finish_in_two_or_three() -> void:
	_config = _config_with_150_kinds()
	check_eq(PitFindPlan.all_kinds(_config).size(), TARGET_KINDS, "150 kinds")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 150
	for size: int in _config.sizes.size():
		var worst: int = 0
		var over: int = 0
		for s: int in 6:
			worst = maxi(worst, _expeditions_to_finish(size, 300 + s * 13, 1.0, rng))
			if _expeditions_to_finish(size, 700 + s * 13, 0.85, rng) > 3:
				over += 1
		check(worst <= 2, "150 kinds, %s pits: all collected within %d expeditions (want 2)" % [
			_config.sizes[size].display_name, worst])
		check(over <= 1, "150 kinds, %s pits, 15 %% skipped: %d of 6 runs needed more than 3" % [
			_config.sizes[size].display_name, over])
