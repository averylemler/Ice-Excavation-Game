extends TestCase
## Rappel hooks: hang a rope over an edge (H), climb it fast, pull it up,
## and ropes are saved with the pit. See DECISIONS "Rappel hooks".

const SKY: float = 40.0

var level: Node3D = null
var player: PlayerController = null
var rappel: RappelService = null


func before_each() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_frames(3)
	GameSession.pit.host_start_pit(4242)
	rappel = GameSession.rappel
	player = level.find_children("*", "PlayerController", true, false)[0] as PlayerController
	await wait_for_loading_screen(level)


func after_each() -> void:
	Input.action_release(InputActions.MOVE_FORWARD)
	SaveService.delete_save()
	level.queue_free()
	await wait_frames(2)


func _view() -> RappelView:
	return level.find_children("*", "RappelView", true, false)[0] as RappelView


func _placer() -> BlueprintPlacer:
	return player.find_children("*", "AutomationPlacer", true, false)[0] as BlueprintPlacer


# Places a rope's blueprint and builds it.
func _rope(top: Vector3, bottom_y: float) -> void:
	GameSession.blueprints.request_place(&"rappel_rope", top, Vector3(top.x, bottom_y, top.z), 0.0)
	GameSession.blueprints.host_finish_all()


# A floor up in the sky with a 5 m ledge on its -X side; edge at x = -1.
func _ledge() -> void:
	_box(Vector3(0.0, SKY, 0.0), Vector3(10.0, 1.0, 10.0))
	_box(Vector3(-2.5, SKY + 3.0, 0.0), Vector3(3.0, 5.0, 4.0))


func _box(center: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	level.add_child(body)
	body.global_position = center


func test_ropes_need_the_hooks_and_have_a_limit() -> void:
	var top: Vector3 = Vector3(0.0, SKY + 5.0, 0.0)
	_rope(top, SKY)
	check_eq(rappel.ropes.size(), 0, "no rope without Rappel Hooks")
	GameSession.upgrades.host_unlock(rappel.config.upgrade)
	_rope(top, top.y - 1.0)
	check_eq(rappel.ropes.size(), 0, "no rope over a tiny drop")
	for i: int in rappel.config.max_ropes + 1:
		_rope(top + Vector3.RIGHT * i, SKY)
	check_eq(rappel.ropes.size(), rappel.config.max_ropes, "at most %d ropes" % rappel.config.max_ropes)
	await wait_frames(1)
	check_eq(_view().shown_count(), rappel.config.max_ropes, "every rope is drawn")
	rappel.request_remove_rope(0)
	check_eq(rappel.ropes.size(), rappel.config.max_ropes - 1, "pulled one up")
	var data: Dictionary = rappel.get_snapshot()
	rappel.reset_for_new_pit()
	check_eq(rappel.ropes.size(), 0, "a new pit has no ropes")
	rappel.load_snapshot(data)
	check_eq(rappel.ropes.size(), rappel.config.max_ropes - 1, "ropes come back from the save")
	var sections: Dictionary = SaveService.build_save_data()["sections"]
	check(sections.has("rappel"), "ropes are in the save file")


func test_hang_a_rope_over_the_edge_and_climb_it_fast() -> void:
	GameSession.upgrades.host_unlock(rappel.config.upgrade)
	_ledge()
	player.global_position = Vector3(-1.4, SKY + 5.5, 0.0)
	player.rotation = Vector3(0.0, -PI * 0.5, 0.0)  # facing +X, over the edge
	player.velocity = Vector3.ZERO
	await wait_frames(4)
	player.camera.look_at(Vector3(1.5, SKY + 0.5, 0.0))  # over the edge, at the floor below
	_placer().start(&"rappel_rope")
	_placer().click()
	check_eq(rappel.ropes.size(), 0, "a blueprint until it is filled with ice")
	GameSession.inventory.host_add_ice(Net.local_peer_id(), 60.0)
	GameSession.blueprints.request_fill(GameSession.blueprints.blueprints[0]["id"] as int)
	check_eq(rappel.ropes.size(), 1, "a rope hangs over the edge")
	if rappel.ropes.is_empty():
		return
	var top: Vector3 = rappel.ropes[0]["top"]
	check(top.x > -1.0 and top.x < 0.0, "just past the edge (x %.2f)" % top.x)
	var bottom: float = rappel.ropes[0]["bottom"]
	check_near(bottom, SKY + 0.5, 0.15, "reaches the floor below")
	# Stand at the foot of the rope facing the wall and climb.
	player.global_position = Vector3(top.x, SKY + 0.5, 0.0)
	player.rotation = Vector3(0.0, PI * 0.5, 0.0)  # facing -X, into the wall
	await wait_frames(3)
	Input.action_press(InputActions.MOVE_FORWARD)
	await wait_frames(6)
	check_near(player.velocity.y, rappel.config.climb_speed, 0.3, "climbs at rope speed, faster than a ladder")
	Input.action_release(InputActions.MOVE_FORWARD)
