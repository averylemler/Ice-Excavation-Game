extends RefCounted
## Writes a model that moves (a bear) as a .glb with one animation per pose,
## for the web viewer. Works with parts that move and with bones.
## Dev tool. Must NOT change game state.

const Bake: GDScript = preload("res://tools/model_lab/model_bake.gd")

var _bake: RefCounted = Bake.new()


## Writes a moving model: `clips` is {clip name: {"seconds", "frames": Array of
## {node path: Transform3D}}}, as recorded by the caller from the live model.
func save_glb(root: Node3D, clips: Dictionary, path: String) -> String:
	var scene: Node3D = Node3D.new()
	scene.name = "Bear"
	_copy_tree(root, scene, scene)
	var player: AnimationPlayer = AnimationPlayer.new()
	scene.add_child(player)
	player.owner = scene
	var still: Dictionary = pose_of(scene)
	var library: AnimationLibrary = AnimationLibrary.new()
	for clip: String in clips:
		library.add_animation(clip, _animation(clips[clip] as Dictionary, still))
	player.add_animation_library("", library)
	return _bake.call(&"write", scene, path)


## Where every part of a live model is right now ({path: Transform3D}); the
## paths match the ones save_animated_glb gives its copy.
func pose_of(root: Node3D) -> Dictionary:
	var out: Dictionary = {}
	_read_pose(root, "", out)
	return out


func _read_pose(node: Node3D, path: String, out: Dictionary) -> void:
	for i: int in node.get_child_count():
		var child: Node3D = node.get_child(i) as Node3D
		if child != null:
			var child_path: String = path.path_join("P%d" % i)
			out[child_path] = child.transform
			_read_pose(child, child_path, out)
			var bones: Skeleton3D = child as Skeleton3D
			for b: int in bones.get_bone_count() if bones != null else 0:
				out[child_path + ":" + bones.get_bone_name(b)] = bones.get_bone_pose(b)


func _copy_tree(from: Node3D, to: Node3D, scene: Node3D) -> void:
	for i: int in from.get_child_count():
		var child: Node3D = from.get_child(i) as Node3D
		if child == null:
			continue
		var copy: Node3D = Node3D.new()
		if child.has_meta(&"fur"):
			pass
		elif child is MeshInstance3D and child.visible and (child as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = child as MeshInstance3D
			var mesh: ArrayMesh = ArrayMesh.new()
			for s: int in mi.mesh.get_surface_count():
				var st: SurfaceTool = SurfaceTool.new()
				st.append_from(mi.mesh, s, Transform3D.IDENTITY)
				st.commit(mesh)
				mesh.surface_set_material(s, _bake.call(&"web_material", mi.get_active_material(s)) as Material)
			copy.free()
			copy = MeshInstance3D.new()
			(copy as MeshInstance3D).mesh = mesh
			(copy as MeshInstance3D).skin = mi.skin
		elif child is Skeleton3D:
			copy.free()
			copy = Skeleton3D.new()
			for b: int in (child as Skeleton3D).get_bone_count():
				(copy as Skeleton3D).add_bone((child as Skeleton3D).get_bone_name(b))
				(copy as Skeleton3D).set_bone_parent(b, (child as Skeleton3D).get_bone_parent(b))
				(copy as Skeleton3D).set_bone_rest(b, (child as Skeleton3D).get_bone_rest(b))
				(copy as Skeleton3D).set_bone_pose(b, (child as Skeleton3D).get_bone_rest(b))
		copy.name = "P%d" % i
		copy.transform = child.transform
		to.add_child(copy)
		copy.owner = scene
		if copy is MeshInstance3D and (copy as MeshInstance3D).skin != null:
			(copy as MeshInstance3D).skeleton = NodePath("..")
		_copy_tree(child, copy, scene)


# `still`: where the parts are without an animation. A part that is held still
# somewhere else (an arm held up) needs its tracks too.
func _animation(clip: Dictionary, still: Dictionary) -> Animation:
	var out: Animation = Animation.new()
	var frames: Array = clip["frames"]
	out.length = clip["seconds"]
	out.loop_mode = Animation.LOOP_LINEAR
	var first: Dictionary = frames[0]
	for path: String in first:
		var moves: bool = frames.any(func(f: Dictionary) -> bool: return not (f[path] as Transform3D).is_equal_approx(still[path] as Transform3D))
		if not moves:
			continue
		var pos: int = out.add_track(Animation.TYPE_POSITION_3D)
		var turn: int = out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(pos, path)
		var size: int = out.add_track(Animation.TYPE_SCALE_3D)
		out.track_set_path(turn, path)
		out.track_set_path(size, path)
		for i: int in frames.size():
			var at: float = out.length * i / (frames.size() - 1)
			var xf: Transform3D = (frames[i] as Dictionary)[path]
			out.position_track_insert_key(pos, at, xf.origin)
			out.rotation_track_insert_key(turn, at, xf.basis.get_rotation_quaternion())
			out.scale_track_insert_key(size, at, xf.basis.get_scale())
	return out
