extends RefCounted
## Steps for tools/chamber_shots.gd: puts each giant find in the chamber in turn
## and photographs it. Must NOT change game state (only the chamber is rebuilt).

const SETTLE_FRAMES: int = 6

var _tree: SceneTree = null
var _out_dir: String = ""
var _camera: Camera3D = Camera3D.new()


## Takes the shots of the giants in `only` (empty = all), then quits.
func run(tree: SceneTree, out_dir: String, only: PackedStringArray) -> void:
	_tree = tree
	_out_dir = out_dir
	SaveService.save_dir = "user://screenshot_saves"
	SaveService.delete_save()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await _frames(10)
	for ui: Node in level.find_children("*", "CanvasLayer", true, false):
		(ui as CanvasLayer).visible = false
	var chamber: PitChamber = level.get_node("Chamber") as PitChamber
	var config: PitConfig = GameSession.pit.config
	chamber.add_child(_camera)
	_camera.fov = 70.0
	for def: SpecimenDefinition in config.final_finds:
		if not only.is_empty() and not only.has(String(def.id)):
			continue
		_camera.get_parent().remove_child(_camera)
		chamber.build(config, def)
		chamber.add_child(_camera)
		_camera.current = true
		var room: Vector3 = PitChamber.room(config, def)
		var base: Vector3 = chamber.floor_spot()
		base.z -= room.z * 0.85
		var middle: Vector3 = base + Vector3.UP * (room.y - config.chamber_headroom) * 0.42
		await _shot(base + Vector3(room.z * 0.95, room.y * 0.75, room.z * 0.95), middle, "%s_drop" % def.id)
		await _shot(base + Vector3(room.z * 0.9, 1.7, room.z * 0.35), middle, "%s_floor" % def.id)
		print("%s: room %s" % [def.id, room])
	tree.quit()


func _shot(at: Vector3, target: Vector3, shot_name: String) -> void:
	_camera.position = at
	_camera.look_at_from_position(_camera.get_parent_node_3d().to_global(at), _camera.get_parent_node_3d().to_global(target))
	await _frames(SETTLE_FRAMES)
	_tree.root.get_texture().get_image().save_jpg(_out_dir.path_join(shot_name + ".jpg"), 0.92)
	print("shot %s" % shot_name)


func _frames(count: int) -> void:
	for i: int in count:
		await _tree.process_frame
