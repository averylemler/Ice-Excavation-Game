class_name WorkerBoard
extends Interactable
## The bear job board at camp: shows the next bear's price (or the igloos
## still needed) and the daily wage. E on it opens the bear list (the level
## listens to `interacted`). Read-only. Must NOT change game state.

var _workers: WorkerService = null
var _sign: Label3D = null
var _title: Label3D = null
var _panel: MeshInstance3D = null


## Builds the board for `workers` and keeps its text up to date.
func build(workers: WorkerService) -> void:
	_workers = workers
	name = "BearJobBoard"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.4, 1.6, 0.3)
	shape.shape = box
	shape.position = Vector3(0.0, 0.8, 0.0)
	add_child(shape)
	var model: Node3D = Node3D.new()
	add_child(model)
	for x: float in [-0.6, 0.6]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var post_mesh: BoxMesh = BoxMesh.new()
		post_mesh.size = Vector3(0.1, 1.6, 0.1)
		post.mesh = post_mesh
		post.material_override = AutomationModels.material("dark")
		post.position = Vector3(x, 0.8, -0.09)  # behind the board, never over its text
		model.add_child(post)
	_panel = MeshInstance3D.new()
	var panel_mesh: BoxMesh = BoxMesh.new()
	panel_mesh.size = Vector3(1.4, 0.8, 0.06)
	_panel.mesh = panel_mesh
	_panel.material_override = ShapeKit.mat(Color(0.1, 0.2, 0.32), 0.8)
	_panel.position = Vector3(0.0, 1.25, 0.0)
	model.add_child(_panel)
	_title = ShapeKit.label(model, "BEAR WORKERS", 40, _panel.position)
	_sign = ShapeKit.label(model, "", 28, _panel.position)
	_sign.modulate = UiStyle.config().white
	workers.bears_changed.connect(refresh)
	GameSession.economy.money_changed.connect(func(_t: int, _d: int, _r: StringName) -> void: refresh())
	if GameSession.village != null:
		GameSession.village.building_added.connect(func(_i: int, _g: int, _l: bool) -> void: refresh())
		GameSession.village.reset.connect(refresh)
	refresh()


## Rewrites the board's text.
func refresh() -> void:
	var locked: bool = not _workers.hire_unlocked()
	var needed: int = _workers.config.igloos_needed
	_sign.text = "%s\nwage %s a day each\nPress E for your bears" % [
		("build %d igloos in Bearville (%d/%d)" % [needed, mini(_workers.igloos_built(), needed), needed]) if locked else "next bear %s" % Format.money(_workers.next_cost()),
		Format.money(_workers.config.daily_fee)]
	UiStyle.fit_board_pair(_title, _sign, _panel)
	prompt = "Press E to see your bears, hire more and give them jobs"
