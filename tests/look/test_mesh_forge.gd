extends TestCase
## The tools and machines built in code (MeshForge): shapes are closed and
## face outward, every tool has its own model, one mesh is shared by all
## copies, nothing gets too heavy to draw, and the parts that move are there.

const LookBake: GDScript = preload("res://tools/model_lab/look_bake.gd")
## Most triangles one tool or machine may have.
const MOST_TRIANGLES: int = 9000


func test_shapes_are_closed_and_face_outward() -> void:
	var box: float = _volume(MeshForge.new().paint(&"red").box(Vector3(1.0, 2.0, 3.0), Vector3(5.0, 0.0, 0.0), 0.0))
	check_near(box, 6.0, 0.001, "a box holds its own volume")
	var worn: float = _volume(MeshForge.new().paint(&"red").box(Vector3.ONE, Vector3.ZERO, 0.05, Vector3(30.0, 40.0, 0.0)))
	check(worn > 0.95 and worn < 1.0, "worn edges take a little off (%.3f)" % worn)
	var bar: float = _volume(MeshForge.new().paint(&"steel").rod(Vector3.ZERO, Vector3(1.0, 1.0, 0.0), 0.5, -1.0, 32))
	check_near(bar, PI * 0.25 * sqrt(2.0), 0.02, "a bar")
	var ball: float = _volume(MeshForge.new().paint(&"steel").ball(Vector3(2.0, 1.0, 1.0), Vector3.ONE, 32))
	check_near(ball, PI / 3.0, 0.04, "an egg")
	var pot: PackedVector2Array = PackedVector2Array([Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.5, 1.0), Vector2(0.5, 0.5), Vector2(0.0, 0.5)])
	check_near(_volume(MeshForge.new().paint(&"steel").lathe(pot, Vector3.ZERO, Vector3.ZERO, 64)), PI * 0.875, 0.02, "a pot is hollow")
	var plate: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(0, 2), Vector2(1, 2), Vector2(1, 0)])
	check_near(_volume(MeshForge.new().paint(&"steel").plate(plate, 0.5)), 1.0, 0.001, "a plate, drawn either way round")


func test_every_tool_has_its_own_model() -> void:
	var seen: Dictionary[Mesh, bool] = {}
	var tools: Array[ToolDefinition] = ToolCatalog.get_all()
	for tool: ToolDefinition in tools:
		check(ToolModels.has_model(tool.model), "%s has a model" % tool.id)
		var model: Node3D = ToolModels.build(tool.model)
		var again: Node3D = ToolModels.build(tool.model)
		var mesh: Mesh = _mesh(model)
		check(mesh == _mesh(again), "%s is built once and shared" % tool.id)
		seen[mesh] = true
		_check_weight(model, String(tool.id))
		check(mesh.get_aabb().get_longest_axis_size() < 0.75, "%s fits in the hand" % tool.id)
		model.free()
		again.free()
	check_eq(seen.size(), tools.size(), "no two tools look the same")
	check(ToolModels.has_model(&"nano_scalpel"), "the scalpel to come has one too")


func test_power_tools_point_ahead() -> void:
	for id: StringName in [&"power_chisel", &"mining_laser", &"heat_gun", &"chainsaw"]:
		var up: Vector3 = ToolCatalog.get_tool(id).held_pose().basis * Vector3.UP
		check(up.z < -0.8, "%s points away from the player" % id)


func test_machines_keep_their_moving_parts() -> void:
	var parts: Dictionary[String, Array] = {
		"robot": [AutomationModels.robot(0.7), "Drill", "Barrel"], "tripod": [AutomationModels.tripod()],
		"hopper": [AutomationModels.hopper(), "Fill", "Gauge"], "compactor": [AutomationModels.compactor(), "Plate"],
		"chute": [AutomationModels.chute()], "belt": [AutomationModels.belt(Vector3.ZERO, Vector3(3.0, 0.0, 0.0), true, 1.0), "Arrows"],
		"splitter": [LineMachineModels.build(LineMachineList.SPLITTER)], "sorter": [LineMachineModels.build(LineMachineList.SORTER)],
		"silo": [LineMachineModels.build(LineMachineList.SILO), "Fill"], "polisher": [LineMachineModels.build(LineMachineList.POLISHER), "Wheel"],
		"ice compactor": [PitMachineModels.ice_compactor()], "crane": [PitMachineModels.crane()], "bucket": [PitMachineModels.bucket()],
	}
	for name: String in parts:
		var model: Node3D = parts[name][0]
		for part: String in parts[name].slice(1):
			check(model.has_node(part), "%s has its %s" % [name, part])
		_check_weight(model, name)
		model.free()


func test_pieces_for_the_web_page() -> void:
	var forge: MeshForge = MeshForge.new().paint(&"red").box(Vector3.ONE, Vector3.ZERO).paint(&"warm_glow").box(Vector3.ONE, Vector3.UP * 2.0)
	var mesh: ArrayMesh = forge.mesh(MeshForge.MACHINE)
	check(LookBake.call(&"is_worn", mesh.surface_get_material(0)) as bool, "knows the material")
	var pieces: Dictionary = (LookBake.new() as RefCounted).call(&"split", mesh, 0)
	check_eq(pieces.size(), 2, "one piece per finish")
	var total: int = 0
	for look: StandardMaterial3D in pieces:
		total += _triangles(pieces[look] as Mesh)
		check(look.emission_enabled == (look.albedo_color.g > 0.5), "only the lamp glows")
	check_eq(total, _triangles(mesh), "no triangle is lost")


func _check_weight(model: Node3D, name: String) -> void:
	var total: int = 0
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		total += _triangles((node as MeshInstance3D).mesh)
	check(total > 0 and total <= MOST_TRIANGLES, "%s has %d triangles" % [name, total])


func _mesh(model: Node3D) -> Mesh:
	return (model.get_child(0) as MeshInstance3D).mesh


func _triangles(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3


# Volume inside the shape; negative when its faces look inward.
func _volume(forge: MeshForge) -> float:
	var faces: PackedVector3Array = forge.mesh(MeshForge.TOOL).get_faces()
	var total: float = 0.0
	for i: int in range(0, faces.size(), 3):
		total += faces[i].dot(faces[i + 2].cross(faces[i + 1])) / 6.0
	return total
