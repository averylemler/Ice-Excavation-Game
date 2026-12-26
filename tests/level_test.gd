class_name LevelTest
extends TestCase
## Base class for tests that need the pit level. (Not in TestCase: the runner
## loads that one before the autoloads this uses exist.)


## Opens the pit level with the pit of this seed, from an empty test save
## folder, and waits until its players are in. The pit is started right after
## the level is added: the level waits two frames before it makes a random pit
## of its own and gives up if another one started, so only one pit is built.
## The caller frees the level.
func open_pit(pit_seed: int = 4242) -> Node3D:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	var level: Node3D = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	GameSession.pit.host_start_pit(pit_seed)
	await wait_frames(3)
	return level
