extends TestCase
## Deeper ice is harder (PitLayer.hardness): chips hold 1/hardness of the ice
## and saws cut slower, in the real pit. The Spoon digs as fast as the Toothpick.

const SEED: int = 4242
const CHIPS: int = 6

var level: Node3D = null
var terrain: PitTerrain = null


func before_each() -> void:
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(SEED)
	terrain = GameSession.ice.block as PitTerrain
	await wait_frames(2)


func after_each() -> void:
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


# One test, because building the pit takes most of the time.
func test_deeper_ice_is_slower_to_dig() -> void:
	var layers: Array[PitLayer] = terrain.config.layers
	check_eq(layers[0].hardness, 1.0, "the top snow digs at full speed")
	for i: int in range(1, layers.size()):
		check(layers[i].hardness > layers[i - 1].hardness, "%s is harder than %s" % [layers[i].display_name, layers[i - 1].display_name])
	var soft: float = _litres_in_layer(0, &"thermal_drill", 24.0)
	for index: int in [2, 4, 6]:
		var got: float = soft / _litres_in_layer(index, &"thermal_drill", 24.0)
		check(got > layers[index].hardness * 0.7 and got < layers[index].hardness * 1.4,
			"layer %d: chips %.1f times smaller, hardness %.1f" % [index, got, layers[index].hardness])
	_check_saws(layers[4])
	_check_spoon()


func _check_saws(layer: PitLayer) -> void:
	var saw: ToolDefinition = ToolCatalog.get_tool(&"chainsaw")
	var deep: Vector3 = terrain.to_global(Vector3(20.0, terrain.config.layer_top(4) - 1.0, 20.0))
	check_near(GameSession.saws.speed_at(saw, deep, -1), saw.saw_speed / layer.hardness, 0.0001, "saws are slower in hard ice")
	check_near(GameSession.saws.speed_at(saw, deep, 3), saw.saw_speed, 0.0001, "full speed in a loose block")


func _check_spoon() -> void:
	var toothpick: ToolDefinition = ToolCatalog.get_tool(&"toothpick")
	var spoon: ToolDefinition = ToolCatalog.get_tool(&"spoon")
	var slow: float = _litres_in_layer(0, &"toothpick", 27.0) / toothpick.swing_cooldown
	check(slow > 0.0, "the toothpick digs")
	check_near(_litres_in_layer(0, &"spoon", 26.0) / spoon.swing_cooldown, slow, slow * 0.15, "the spoon digs as fast (Avery 2026-12-25)")


# Average litres of one chip of `tool_id` into a fresh flat floor in the middle of a layer.
func _litres_in_layer(index: int, tool_id: StringName, z: float) -> float:
	if not GameSession.upgrades.owns_tool(tool_id):
		GameSession.upgrades.host_unlock(GameSession.upgrades.get_tool_upgrade(tool_id).id)
	var y: float = terrain.config.layer_top(index) - 1.5
	var got: Array[float] = []
	var note: Callable = func(_op: CarveOp, result: IceCarveResult, _peer: int) -> void: got.append(result.litres)
	for i: int in CHIPS:
		var at: Vector3 = Vector3(17.5 + i * 1.5, y, z)
		GameSession.ice.host_carve_exact(CarveOp.create(at + Vector3.UP * 0.6, 0.6, 0.0, i + 1, 0.0, 0.0))
		GameSession.ice._last_swing_msec.clear()
		GameSession.ice.carve_applied.connect(note)
		GameSession.ice.request_carve(terrain.to_global(at), Vector3.DOWN, tool_id)
		GameSession.ice.carve_applied.disconnect(note)
	return got.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / CHIPS
