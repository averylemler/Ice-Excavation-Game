extends RefCounted
## Turns a model as the game shows it into plain meshes: counts its triangles,
## makes a fingerprint (changes when its shape or colours change, and only
## then) and writes a .glb file the web viewer can open. Hidden parts
## (gameplay stand-ins, collision) are left out; sign text is listed separately.
## Dev tool. Must NOT change game state.

const TEXTURE_SIZE: int = 1024
const TEXTURE_QUALITY: float = 0.8


## The visible shapes under `root`: {"node", "mesh", "materials", "xforms"}
## (transforms in root's space, several for a MultiMesh).
func parts(root: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node: Node in _all_nodes(root):
		var shown: Node3D = node as Node3D
		if shown == null or not _visible_in(shown, root):
			continue
		var at: Transform3D = _in_root(shown, root)
		if shown is MeshInstance3D and (shown as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = shown as MeshInstance3D
			var mats: Array[Material] = []
			for s: int in mi.mesh.get_surface_count():
				mats.append(mi.get_active_material(s))
			out.append({"node": shown, "mesh": mi.mesh, "materials": mats, "xforms": [at]})
		elif shown is MultiMeshInstance3D:
			var view: MultiMeshInstance3D = shown as MultiMeshInstance3D
			var multi: MultiMesh = view.multimesh
			var count: int = multi.visible_instance_count if multi.visible_instance_count >= 0 else multi.instance_count
			var xforms: Array[Transform3D] = []
			for i: int in count:
				xforms.append(at * multi.get_instance_transform(i))
			var mats: Array[Material] = [view.material_override if view.material_override != null else multi.mesh.surface_get_material(0)]
			out.append({"node": shown, "mesh": multi.mesh, "materials": mats, "xforms": xforms})
	return out


## The texts on the model's signs, for the web viewer to draw (a .glb can't
## hold text): text, title (which font), color, edge, size and pixel (metres
## per font pixel), and at (12 numbers: the x, y, z axes and the position).
func labels(root: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node: Node in _all_nodes(root):
		var label: Label3D = node as Label3D
		if label == null or not _visible_in(label, root):
			continue
		var at: Transform3D = _in_root(label, root)
		var numbers: Array[float] = []
		for v: Vector3 in [at.basis.x, at.basis.y, at.basis.z, at.origin]:
			numbers.append_array([snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)])
		out.append({"text": label.text, "title": label.font != null and label.font.get_font_name().contains("Lilita"),
				"color": label.modulate.to_html(false), "edge": label.outline_modulate.to_html(false),
				"size": label.font_size, "pixel": label.pixel_size, "outline": label.outline_size, "at": numbers})
	return out


## Triangles the model draws.
func triangles(shapes: Array[Dictionary]) -> int:
	var total: int = 0
	for part: Dictionary in shapes:
		var mesh: Mesh = part["mesh"]
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			var count: int = (index as PackedInt32Array).size() if index != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			total += count / 3 * (part["xforms"] as Array).size()
	return total


## Box around the visible shapes, in root's space.
func bounds(shapes: Array[Dictionary]) -> AABB:
	var box: AABB = AABB()
	for i: int in shapes.size():
		var local: AABB = (shapes[i]["mesh"] as Mesh).get_aabb()
		for xf: Transform3D in shapes[i]["xforms"]:
			box = xf * local if not box.has_volume() else box.merge(xf * local)
	return box


## A short code that is the same as long as the model looks the same.
func fingerprint(root: Node3D, shapes: Array[Dictionary]) -> String:
	var hashes: HashingContext = HashingContext.new()
	hashes.start(HashingContext.HASH_MD5)
	for part: Dictionary in shapes:
		var mesh: Mesh = part["mesh"]
		for s: int in mesh.get_surface_count():
			hashes.update(var_to_bytes(mesh.surface_get_arrays(s)))
		for m: Material in part["materials"]:
			hashes.update(_looks_of(m).to_utf8_buffer())
		for xf: Transform3D in part["xforms"]:
			hashes.update(("%.4v %.4v" % [xf.origin, xf.basis.get_scale()] + "%.4v" % xf.basis.get_euler()).to_utf8_buffer())
	for node: Node in _all_nodes(root):
		if node is Light3D and _visible_in(node as Node3D, root):
			hashes.update(_looks_of(node).to_utf8_buffer())
	hashes.update((JSON.stringify(labels(root)) + " ").to_utf8_buffer())
	return hashes.finish().hex_encode()


## Writes the model to `path` (.glb). Shapes that share a material become one
## mesh. Returns an error message, or "".
func save_glb(shapes: Array[Dictionary], path: String) -> String:
	var tools: Dictionary[Material, SurfaceTool] = {}
	for part: Dictionary in shapes:
		var mesh: Mesh = part["mesh"]
		for s: int in mesh.get_surface_count():
			var mat: Material = (part["materials"] as Array)[s]
			if not tools.has(mat):
				tools[mat] = SurfaceTool.new()
			for xf: Transform3D in part["xforms"]:
				tools[mat].append_from(mesh, s, xf)
	var baked: ArrayMesh = ArrayMesh.new()
	for mat: Material in tools:
		tools[mat].commit(baked)
		baked.surface_set_material(baked.get_surface_count() - 1, _web_material(mat))
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = "Model"
	view.mesh = baked
	var scene: Node3D = Node3D.new()
	scene.add_child(view)
	return _write(scene, path)


## Writes a moving model: `clips` is {clip name: {"seconds", "frames": Array of
## {node path: Transform3D}}}, as recorded by the caller from the live model.
func save_animated_glb(root: Node3D, clips: Dictionary, path: String) -> String:
	var scene: Node3D = Node3D.new()
	scene.name = "Bear"
	_copy_tree(root, scene, scene)
	var player: AnimationPlayer = AnimationPlayer.new()
	scene.add_child(player)
	player.owner = scene
	var library: AnimationLibrary = AnimationLibrary.new()
	for clip: String in clips:
		library.add_animation(clip, _animation(clips[clip] as Dictionary))
	player.add_animation_library("", library)
	return _write(scene, path)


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


func _copy_tree(from: Node3D, to: Node3D, scene: Node3D) -> void:
	for i: int in from.get_child_count():
		var child: Node3D = from.get_child(i) as Node3D
		if child == null:
			continue
		var copy: Node3D = Node3D.new()
		if child is MeshInstance3D and child.visible and (child as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = child as MeshInstance3D
			var mesh: ArrayMesh = ArrayMesh.new()
			for s: int in mi.mesh.get_surface_count():
				var st: SurfaceTool = SurfaceTool.new()
				st.append_from(mi.mesh, s, Transform3D.IDENTITY)
				st.commit(mesh)
				mesh.surface_set_material(s, _web_material(mi.get_active_material(s)))
			copy.free()
			copy = MeshInstance3D.new()
			(copy as MeshInstance3D).mesh = mesh
		copy.name = "P%d" % i
		copy.transform = child.transform
		to.add_child(copy)
		copy.owner = scene
		_copy_tree(child, copy, scene)


func _animation(clip: Dictionary) -> Animation:
	var out: Animation = Animation.new()
	var frames: Array = clip["frames"]
	out.length = clip["seconds"]
	out.loop_mode = Animation.LOOP_LINEAR
	var first: Dictionary = frames[0]
	for path: String in first:
		var moves: bool = frames.any(func(f: Dictionary) -> bool: return not (f[path] as Transform3D).is_equal_approx(first[path] as Transform3D))
		if not moves:
			continue
		var pos: int = out.add_track(Animation.TYPE_POSITION_3D)
		var turn: int = out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(pos, path)
		out.track_set_path(turn, path)
		for i: int in frames.size():
			var at: float = out.length * i / (frames.size() - 1)
			var xf: Transform3D = (frames[i] as Dictionary)[path]
			out.position_track_insert_key(pos, at, xf.origin)
			out.rotation_track_insert_key(turn, at, xf.basis.get_rotation_quaternion())
	return out


func _write(scene: Node3D, path: String) -> String:
	var document: GLTFDocument = GLTFDocument.new()
	document.image_format = "JPEG"
	document.lossy_quality = TEXTURE_QUALITY
	var state: GLTFState = GLTFState.new()
	var error: Error = document.append_from_scene(scene, state)
	if error == OK:
		error = document.write_to_filesystem(state, path)
	scene.free()
	return "" if error == OK else "%s: %s" % [path, error_string(error)]


# A copy of a material with only what a web page can show: noise projected
# from three sides and shaders are dropped, big pictures are made smaller.
func _web_material(mat: Material) -> StandardMaterial3D:
	var base: BaseMaterial3D = mat as BaseMaterial3D
	var out: StandardMaterial3D = StandardMaterial3D.new()
	if base == null:
		out.albedo_color = Color(0.75, 0.88, 0.97)
		return out
	out.albedo_color = base.albedo_color
	out.roughness = base.roughness
	out.metallic = base.metallic
	out.transparency = base.transparency
	out.cull_mode = base.cull_mode
	out.vertex_color_use_as_albedo = base.vertex_color_use_as_albedo
	if base.emission_enabled:
		out.emission_enabled = true
		out.emission = base.emission
		out.emission_energy_multiplier = base.emission_energy_multiplier
	if base.uv1_triplanar:
		return out
	out.albedo_texture = _smaller(base.albedo_texture)
	out.metallic_texture = _smaller(base.metallic_texture)
	out.metallic_texture_channel = base.metallic_texture_channel
	out.roughness_texture = out.metallic_texture if base.roughness_texture == base.metallic_texture else _smaller(base.roughness_texture)
	out.roughness_texture_channel = base.roughness_texture_channel
	if base.normal_enabled:
		out.normal_enabled = true
		out.normal_texture = _smaller(base.normal_texture)
	return out


func _smaller(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var image: Image = texture.get_image()
	if image == null:
		return null
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	if maxi(image.get_width(), image.get_height()) > TEXTURE_SIZE:
		var factor: float = float(TEXTURE_SIZE) / maxi(image.get_width(), image.get_height())
		image.resize(roundi(image.get_width() * factor), roundi(image.get_height() * factor), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


# Everything stored about a material or light, as text. Pictures and shaders
# count by their content.
func _looks_of(thing: Object) -> String:
	if thing == null:
		return "-"
	var out: PackedStringArray = [thing.get_class()]
	for p: Dictionary in thing.get_property_list():
		var name: String = p["name"]
		if (p["usage"] as int) & PROPERTY_USAGE_STORAGE == 0 or name.begins_with("resource_") or name.begins_with("metadata/") or name in ["script", "owner"]:
			continue
		var value: Variant = thing.get(name)
		if value is Texture2D:
			value = _texture_code(value as Texture2D)
		elif value is Shader:
			value = (value as Shader).code.md5_text()
		elif value is Object:
			value = _looks_of(value as Object)
		out.append("%s=%s" % [name, value])
	return "|".join(out)


func _texture_code(texture: Texture2D) -> String:
	if texture is NoiseTexture2D:
		return _looks_of((texture as NoiseTexture2D).noise)
	var image: Image = texture.get_image()
	return "none" if image == null else str(hash(image.get_data()))


func _all_nodes(root: Node) -> Array[Node]:
	var out: Array[Node] = [root]
	out.append_array(root.find_children("*", "", true, false))
	return out


func _visible_in(node: Node3D, root: Node3D) -> bool:
	var at: Node = node
	while at != root:
		if at is Node3D and not (at as Node3D).visible:
			return false
		at = at.get_parent()
	return true


func _in_root(node: Node3D, root: Node3D) -> Transform3D:
	return root.global_transform.affine_inverse() * node.global_transform
