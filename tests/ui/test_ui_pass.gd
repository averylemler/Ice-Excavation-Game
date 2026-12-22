extends TestCase
## The UI pass (Avery): prompts split into keycap parts, every world sign's
## text fits on its sign, the controls list knows every key, and the level's
## build menu, bear list and hints work. The level tests use the Small pit.

var level: Node3D = null


func after_each() -> void:
	if level != null:
		SaveService.delete_save()
		level.queue_free()
		level = null
	await wait_frames(2)


func _parts(prompt: String) -> String:
	var out: PackedStringArray = []
	for part: Dictionary in PromptParser.parse(prompt):
		out.append("[%s] %s" % [part["key"], part["text"]])
	return " ".join(out)


func test_prompts_become_keycaps() -> void:
	check_eq(_parts("Press E to take the ladder down"), "[E] Take the ladder down", "Press E to ...")
	check_eq(_parts("E: empty the robot's bin into your pack (12 L)   G: pick the robot up"),
			"[E] Empty the robot's bin into your pack (12 L) [G] Pick the robot up", "two keys in one prompt")
	check_eq(_parts("Right-click: give this bear a job"), "[Right-click] Give this bear a job", "mouse button")
	check_eq(_parts("Block Compactor: 12 / 40 L for the next block"), "[] Block Compactor: 12 / 40 L for the next block",
			"a name with a colon is not a key")
	check_eq(_parts("Empty chest"), "[] Empty chest", "no key")
	check_eq(PromptParser.parse("").size(), 0, "no prompt, no parts")


func test_floating_signs_grow_to_fit_their_text() -> void:
	var holder: Node3D = Node3D.new()
	tree.root.add_child(holder)
	var tag: SignTag = SignTag.make(holder, Vector3.ZERO, "ICE ROBOT 1\nDigging 3.2 m down\nbin 140 / 400 L")
	check(tag.text_fits(), "robot sign fits (%s)" % tag.backing_size())
	var small: Vector2 = tag.backing_size()
	tag.text = "BLOCK COMPACTOR\n12 / 40 L\nsends blocks to the bear, who pays a lot for them"
	check(tag.text_fits(), "longer text still fits")
	check(tag.backing_size().x > small.x, "the backing grew with the text")
	holder.queue_free()


func test_board_signs_fit() -> void:
	var sign: Node3D = (load("res://levels/props/dig_here_sign.tscn") as PackedScene).instantiate() as Node3D
	var text: Label3D = sign.get_node("Text") as Label3D
	var plank: BoxMesh = (sign.get_node("Board") as MeshInstance3D).mesh as BoxMesh
	var need: Vector2 = UiStyle.text_size_3d(text)
	check(need.x <= plank.size.x and need.y <= plank.size.y, "DIG HERE fits its plank (%s in %s)" % [need, plank.size])
	sign.free()
	var holder: Node3D = Node3D.new()
	var board: MeshInstance3D = ShapeKit.box(holder, Vector3(0.5, 0.2, 0.05), ShapeKit.mat(Color.BROWN), Vector3.ZERO)
	var label: Label3D = ShapeKit.board_label(holder, board, "OWL MUSEUM OF THE ICE", 72)
	var size: Vector3 = (board.mesh as BoxMesh).size
	var text_size: Vector2 = UiStyle.text_size_3d(label)
	check(text_size.x < size.x and text_size.y < size.y, "a small board grows to fit its text")
	check(label.font == UiStyle.config().title_font, "capital one-line names use the title font")
	holder.free()


func test_controls_list_knows_every_key() -> void:
	for line: String in ControlsList.describe():
		check(not line.begins_with("?"), "key known: %s" % line)
	check_eq(UiStyle.key_name(InputActions.BUILD_MENU), "B", "B opens the build menu")
	check_eq(UiStyle.key_name(InputActions.ASSIGN_ROLE), "Right-click", "mouse buttons have names")


func test_build_menu_bear_list_and_hints_in_the_level() -> void:
	SaveService.save_dir = "user://test_saves"
	SaveService.delete_save()
	PitLaunch.new_pit_size = 0
	level = (load("res://levels/pit_site.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	await wait_for_loading_screen(level)
	var ui: PitSiteUi = level.get_node("Ui") as PitSiteUi
	var lines: PackedStringArray = ui.build_menu.describe()
	check_eq(lines.size(), 13, "13 things to build: 9 machines (the Trading Chute is new) and 4 Building & Decor cards")
	check(lines.has("Decor:no"), "the Decor card is there, locked before buying decor")
	check(lines.has("Ladder:yes"), "ladders need nothing")
	check(lines.has("Ice Robot:no"), "no robot before buying one")
	ui.build_menu.open()
	check(ui.build_menu.is_open(), "menu opens")
	ui.build_menu.close()
	await wait_frames(12)
	var hints: String = (level.get_node("%Hud") as Hud).shown_hints()
	check(hints.contains("|Chip the ice") and hints.contains("B|Build"), "hints show chipping and the build menu: %s" % hints)
	await _check_corner()
	var automation: PitSiteAutomation = level.get_node("Automation") as PitSiteAutomation
	GameSession.economy.host_add_money(1000000, &"test")
	GameSession.milestones.host_reach(50.0)
	var village: VillageService = GameSession.village
	while not GameSession.workers.hire_unlocked() and not village.waits_for_deeper_ice() and not village.is_complete():
		village.host_add_sale(village.needed(), 1)  # bears need 3 igloos in Bearville
	automation.worker_view.board_used.emit()
	check(automation.roster.is_open(), "E on the job board opens the bear list")
	GameSession.workers.request_hire()
	await wait_frames(2)
	check_eq(automation.roster.describe(), PackedStringArray(["Bear 1: Idle"]), "a hired bear is listed")
	automation.roster.close()


# The warmth meter is never under the control tips, and the tips can be hidden (Avery).
func _check_corner() -> void:
	var hud: Hud = level.get_node("%Hud") as Hud
	var hazards: PitSiteHazards = level.get_node("Hazards") as PitSiteHazards
	var old_path: String = GameSettings.path
	GameSettings.path = "user://test_settings.cfg"
	GameSettings.current().set_control_tips(true)
	hazards.cold.set_warmth(20.0)
	await wait_frames(3)
	var tips: Control = hud.find_children("*", "ContextHints", true, false)[0].get_parent() as Control
	var warmth: Control = hazards.warmth_card()
	check(warmth.is_visible_in_tree() and tips.is_visible_in_tree(), "warmth and tips both show")
	check(not warmth.get_global_rect().intersects(tips.get_global_rect()), "the tips don't cover the warmth meter")
	GameSettings.current().set_control_tips(false)
	await wait_frames(2)
	check(not hud.are_tips_shown() and warmth.is_visible_in_tree(), "tips off: only the warmth meter stays")
	GameSettings.current().set_control_tips(true)
	hazards.cold.set_warmth(hazards.cold.config.max_warmth)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_settings.cfg"))
	GameSettings.path = old_path
