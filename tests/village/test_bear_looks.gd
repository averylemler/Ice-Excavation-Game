extends TestCase
## How the bears look: every outfit can be worn and changed, the fur has as
## many layers as the graphics level asks for, knees bend without coming
## apart, and bears blink, look around and at a player close by.


func test_wears_every_outfit() -> void:
	var bear: PolarBear = PolarBear.new()
	tree.root.add_child(bear)
	for wear: BearSkin.Wear in BearSkin.CLOTHES:
		bear.wear(wear, Color.ORANGE)
		await wait_frames(2)
		for piece: String in ["scarf", "apron", "vest", "hat", "smock", "beret"]:
			var worn: bool = bear.find_children(piece.capitalize() + "*", "MeshInstance3D", true, false).size() == 1
			check_eq(worn, piece in BearSkin.CLOTHES[wear], "outfit %d and its %s" % [wear, piece])
	bear.free()


func test_fur_follows_the_graphics_level() -> void:
	var settings: GameSettings = GameSettings.current()
	var before: int = settings.quality
	var bear: PolarBear = PolarBear.new()
	tree.root.add_child(bear)
	var fur: Node = bear.find_children("Fur", "", true, false)[0]
	for level: int in GameSettings.CONFIG.presets.size():
		settings.quality = level
		settings.changed.emit()
		await wait_frames(2)
		var detail: int = GameSettings.CONFIG.presets[level].fur_detail
		check_eq(fur.get_child_count(), 0 if BearSkin.LOOK.near_layers[detail] == 0 else 2, "fur close by and further away at level %d" % level)
		if fur.get_child_count() > 0:
			var one: int = (load(BearFur.MESH) as ArrayMesh).surface_get_array_index_len(0)
			var all: int = ((fur.get_child(0) as MeshInstance3D).mesh as ArrayMesh).surface_get_array_index_len(0)
			check_eq(all, one * BearSkin.LOOK.near_layers[detail], "layers at level %d" % level)
	settings.quality = before
	settings.changed.emit()
	bear.free()


func test_knees_reach_the_paws() -> void:
	var skin: BearSkin = BearSkin.make(BearSkin.BUILT_SCALE)
	for ahead: float in [-0.2, 0.0, 0.2]:
		for lift: float in [0.0, 0.12]:
			var ankle: Vector3 = BearSkin.ANKLE + Vector3(0.0, lift, ahead)
			skin.aim_leg(1, Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, ankle))
			var knee: Vector3 = skin.get_bone_pose_position(BearSkin.SHINS[1])
			check_near(knee.distance_to(BearSkin.HIP), BearSkin.KNEE.distance_to(BearSkin.HIP), 0.002, "the thigh keeps its length")
			check(absf(knee.distance_to(ankle) - BearSkin.KNEE.distance_to(BearSkin.ANKLE)) < 0.03, "the shin reaches the paw")
			check(knee.z > lerpf(BearSkin.HIP.z, ankle.z, 0.5) - 0.01, "the knee bends forward")
	skin.free()


func test_looks_alive() -> void:
	var life: BearLife = BearLife.new(3)
	var blinks: int = 0
	var shut: bool = false
	var turned: float = 0.0
	for i: int in 1800:
		life.step(1.0 / 60.0, 0.0, Vector3.ZERO)
		if life.blink > 0.8 and not shut:
			blinks += 1
		shut = life.blink > 0.8
		turned = maxf(turned, absf(life.look.x))
	check(blinks >= 4 and blinks <= 20, "blinks now and then (%d in 30 s)" % blinks)
	check(turned > 0.2 and turned <= BearLife.TURN, "looks around")
	for i: int in 120:
		life.step(1.0 / 60.0, 0.0, Vector3(1.0, 0.0, 2.0))
	check_near(life.look.x, atan2(1.0, 2.0), 0.05, "looks at someone close by")
