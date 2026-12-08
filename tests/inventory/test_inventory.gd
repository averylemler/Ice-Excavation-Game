extends TestCase
## The pack (features/inventory/inventory_service.gd) on its own, without a
## level: capacity cap, value share when selling, compacting, saving.
## Runs offline, so this PC is the host.

const CONFIG: InventoryConfig = preload("res://data/inventory_config.tres")

var pack: InventoryService = null


func before_each() -> void:
	pack = InventoryService.new()
	pack.config = CONFIG
	tree.root.add_child(pack)


func after_each() -> void:
	pack.queue_free()
	await wait_frames(1)


func test_empty_pack() -> void:
	check_eq(pack.get_litres(1), 0.0, "nothing carried")
	check_eq(pack.get_best_rate(1), -1.0, "no best rate yet")
	check_near(pack.get_capacity(), CONFIG.base_pack_capacity, 0.0001, "base capacity without upgrades")


func test_add_is_capped_and_value_is_shared() -> void:
	var cap: float = pack.get_capacity()
	var fulls: Array[int] = []
	pack.pack_full.connect(func(peer: int) -> void: fulls.append(peer))
	pack.host_add_ice(1, cap * 2.0, cap * 6.0)  # ice worth x3, only half fits
	check_near(pack.get_litres(1), cap, 0.0001, "capped at capacity")
	check_near(pack.get_value(1), cap * 3.0, 0.0001, "only the part that fitted counts")
	check_near(pack.get_best_rate(1), 3.0, 0.0001, "best rate = x3")
	check(pack.is_full(1), "full")
	pack.host_add_ice(1, 5.0)
	check_eq(fulls, [1] as Array[int], "pack_full only once, when it becomes full")


func test_value_defaults_to_litres() -> void:
	pack.host_add_ice(2, 4.0)
	check_near(pack.get_value(2), 4.0, 0.0001, "top layer ice worth x1")
	check_eq(pack.get_litres(1), 0.0, "other players' packs untouched")


func test_remove_keeps_value_per_litre() -> void:
	pack.host_add_ice(1, 10.0, 30.0)
	pack.host_remove_ice(1, 4.0)
	check_near(pack.get_litres(1), 6.0, 0.0001, "6 L left")
	check_near(pack.get_value(1), 18.0, 0.0001, "the rest keeps its x3 value")
	pack.host_remove_ice(1, 100.0)
	check_near(pack.get_litres(1), 0.0, 0.0001, "never below empty")
	check_eq(pack.get_best_rate(1), -1.0, "an empty pack forgets its best rate")


func test_compact_frees_space_not_value() -> void:
	pack.host_add_ice(1, 12.0, 24.0)
	var freed: float = pack.host_compact(1, 3.0)
	check_near(freed, 8.0, 0.0001, "12 L pressed to a third frees 8 L")
	check_near(pack.get_litres(1), 4.0, 0.0001, "4 L left")
	check_near(pack.get_value(1), 24.0, 0.0001, "worth the same")
	check_near(pack.host_compact(1, 3.0), 0.0, 0.0001, "already pressed ice can't be pressed again")


func test_snapshot_round_trip() -> void:
	pack.host_add_ice(1, 5.0, 10.0)
	pack.host_add_ice(3, 2.0)
	var data: Dictionary = pack.get_snapshot()
	var other: InventoryService = InventoryService.new()
	other.config = CONFIG
	tree.root.add_child(other)
	other.load_snapshot(data)
	check_near(other.get_litres(1), 5.0, 0.0001, "peer 1 litres restored")
	check_near(other.get_value(1), 10.0, 0.0001, "peer 1 value restored")
	check_near(other.get_litres(3), 2.0, 0.0001, "peer 3 litres restored")
	other.queue_free()
