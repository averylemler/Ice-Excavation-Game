extends TestCase
## Find Scanner (features/scanner/scanner.gd) without a level: range from the
## owned scanner upgrades, refusing without one, and the cheat scan.

const CONFIG: ScannerConfig = preload("res://data/scanner/scanner_config.tres")

var scanner: Scanner = null
var upgrades: UpgradeService = null
var specimens: SpecimenService = null
var player: Node3D = null


func before_each() -> void:
	upgrades = UpgradeService.new()
	specimens = SpecimenService.new()
	player = Node3D.new()
	scanner = Scanner.new()
	scanner.config = CONFIG
	for node: Node in [upgrades, specimens, player, scanner]:
		tree.root.add_child(node)
	scanner.setup(upgrades, specimens)
	scanner.player = player


func after_each() -> void:
	for node: Node in [upgrades, specimens, player, scanner]:
		node.queue_free()
	await wait_frames(1)


func test_range_is_the_best_owned_scanner() -> void:
	check_eq(scanner.current_range(), 0.0, "no scanner, no range")
	upgrades.load_snapshot({"owned": PackedStringArray([CONFIG.upgrades[1]])})
	check_near(scanner.current_range(), CONFIG.ranges[1], 0.0001, "second scanner's range")
	upgrades.load_snapshot({"owned": PackedStringArray([CONFIG.upgrades[0], CONFIG.upgrades[2]])})
	check_near(scanner.current_range(), CONFIG.ranges[2], 0.0001, "best one wins")


func test_refused_without_a_scanner() -> void:
	var refused: Array[String] = []
	scanner.scan_refused.connect(func(reason: String) -> void: refused.append(reason))
	scanner.scan()
	check_eq(refused.size(), 1, "refused")
	check_eq(scanner.scans, 0, "no scan happened")


func test_scan_starts_cooldown() -> void:
	upgrades.load_snapshot({"owned": PackedStringArray([CONFIG.upgrades[0]])})
	var results: Array[float] = []
	scanner.scanned.connect(func(count: int, range_m: float) -> void: results.append_array([float(count), range_m]))
	scanner.scan()
	check_eq(results, [0.0, CONFIG.ranges[0]] as Array[float], "no finds in range of the first scanner")
	check_near(scanner.cooldown_left(), CONFIG.cooldown_seconds, 0.0001, "recharging")
	var refused: Array[String] = []
	scanner.scan_refused.connect(func(reason: String) -> void: refused.append(reason))
	scanner.scan()
	check_eq(refused.size(), 1, "second scan refused while recharging")
	scanner.scan(true)
	check_eq(scanner.scans, 2, "the cheat scan ignores the recharge")
	check_near(results[3], CONFIG.ranges[CONFIG.ranges.size() - 1], 0.0001, "and uses the longest range")
