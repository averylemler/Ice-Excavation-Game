extends TestCase
## Tools keep working with a full pack (Avery): the ice is still dug, nothing
## is collected, and the HUD flashes the pack full warning.
## See DECISIONS 2026-12-20 "Tools work with a full pack".

const SEED: int = 4242

var level: Node3D = null
var terrain: PitTerrain = null
var warnings: Array[int] = []


func before_each() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	terrain = GameSession.ice.block as PitTerrain
	warnings.clear()
	GameSession.inventory.pack_full_warning.connect(func(peer: int) -> void: warnings.append(peer))
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _use(x: float, z: float, tool: StringName) -> void:
	GameSession.ice._last_swing_msec.clear()
	GameSession.ice.request_carve(terrain.to_global(Vector3(x, terrain.surface_y() + 0.01, z)), Vector3.DOWN, tool)


func _fill_pack() -> void:
	GameSession.inventory.host_add_ice(1, GameSession.inventory.get_capacity(), 0.0)
	warnings.clear()


func test_chipping_with_a_full_pack_digs_but_collects_nothing() -> void:
	_fill_pack()
	var litres: float = GameSession.inventory.get_litres(1)
	var value: float = GameSession.inventory.get_value(1)
	var probe: Vector3 = Vector3(21.0, terrain.surface_y() - 0.01, 23.0)
	_use(21.0, 23.0, &"toothpick")
	check_eq(GameSession.ice.total_carves, 1, "the toothpick still chips with a full pack")
	check(terrain.sample(probe) > 0.0, "the ice under it is gone")
	check_near(GameSession.inventory.get_litres(1), litres, 0.0001, "no ice collected")
	check_near(GameSession.inventory.get_value(1), value, 0.0001, "pack value unchanged")
	check_eq(warnings, [1] as Array[int], "the pack full warning fired for this player")
	var hud: Hud = level.get_node("%Hud") as Hud
	check(hud.is_pack_warning_shown(), "the HUD flashes the warning")


func test_filling_up_warns_and_a_miss_does_not() -> void:
	GameSession.inventory.host_add_ice(1, GameSession.inventory.get_capacity() - 0.001, 0.0)
	warnings.clear()
	_use(21.0, 23.0, &"toothpick")
	check(GameSession.inventory.is_full(1), "that chip filled the pack")
	check_eq(warnings.size(), 1, "becoming full flashes the warning once")
	warnings.clear()
	GameSession.ice._last_swing_msec.clear()
	GameSession.ice.request_carve(terrain.to_global(Vector3(21.0, terrain.surface_y() + 3.0, 23.0)), Vector3.DOWN, &"toothpick")
	check(warnings.is_empty(), "a swing that hits no ice doesn't warn")


func test_heat_tool_with_canister_and_full_pack_keeps_melting() -> void:
	GameSession.upgrades.host_unlock(&"tool_hair_dryer")
	GameSession.upgrades.host_unlock(&"water_canister")
	_fill_pack()
	var litres: float = GameSession.inventory.get_litres(1)
	_use(21.0, 23.0, &"hair_dryer")
	check_eq(GameSession.ice.total_carves, 1, "the hair dryer still melts")
	check_near(GameSession.inventory.get_litres(1), litres, 0.0001, "no water collected")
	check_eq(warnings, [1] as Array[int], "warning fired")


func test_heat_tool_without_canister_does_not_warn() -> void:
	GameSession.upgrades.host_unlock(&"tool_hair_dryer")
	_fill_pack()
	_use(21.0, 23.0, &"hair_dryer")
	check_eq(GameSession.ice.total_carves, 1, "melted")
	check(warnings.is_empty(), "the water drains anyway, so a full pack changes nothing")
