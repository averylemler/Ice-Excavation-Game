extends RefCounted
## The "compare" job, second half of before_after.sh: puts the before and
## after picture of each changed model side by side (<id>.jpg), counts the
## pixels that differ, and writes report.md and report.json. A model counts as
## changed when its fingerprint or any pixel is different.
## The folder needs before/ and after/, each with scan.json and pictures.
## Options: --before=<name of the old version>, --after=<name>, --list (only
## write changed.txt, the ids whose fingerprint differs, before any pictures).

const BAR: int = 34
const PAPER: Color = Color("20262b")
## A colour difference (0..1) smaller than this is rounding, not a change.
const NOISE: float = 0.012

var _dir: String = ""


## Compares the two folders. Always true: a change is not a failure.
func run(tree: SceneTree, out_dir: String, options: Dictionary[String, String]) -> bool:
	_dir = out_dir
	var before: Dictionary[String, Dictionary] = _scan("before")
	var after: Dictionary[String, Dictionary] = _scan("after")
	if options.has("list"):
		var ids: PackedStringArray = PackedStringArray()
		for id: String in _all_ids(before, after):
			if _print_of(before, id) != _print_of(after, id):
				ids.append(id)
		FileAccess.open(_dir.path_join("changed.txt"), FileAccess.WRITE).store_string(",".join(ids))
		# Both versions are framed the same way, so the pictures line up, with
		# room for the bigger of the two.
		var frames: Dictionary[String, Dictionary] = after.duplicate(true)
		for id: String in before:
			if frames.has(id):
				var both: AABB = _box(before[id]).merge(_box(after[id]))
				frames[id]["bounds"] = [both.position.x, both.position.y, both.position.z, both.size.x, both.size.y, both.size.z]
			else:
				frames[id] = before[id]
		FileAccess.open(_dir.path_join("frames.json"), FileAccess.WRITE).store_string(JSON.stringify(frames.values()))
		print("%d of %d models changed shape or colours" % [ids.size(), frames.size()])
		return true
	var rows: Array[Dictionary] = []
	for id: String in _all_ids(before, after):
		var row: Dictionary = await _row(tree, id, before, after)
		if not row.is_empty():
			rows.append(row)
	_write_report(rows, before.size(), after.size(), str(options.get("before", "before")), str(options.get("after", "after")),
			_pictures("after").size())
	return true


func _box(entry: Dictionary) -> AABB:
	var b: Array = entry["bounds"]
	return AABB(Vector3(b[0] as float, b[1] as float, b[2] as float), Vector3(b[3] as float, b[4] as float, b[5] as float))


# One model's comparison, or {} when nothing about it changed.
func _row(tree: SceneTree, id: String, before: Dictionary[String, Dictionary], after: Dictionary[String, Dictionary]) -> Dictionary:
	var names: Dictionary[String, bool] = {}
	for side: String in ["before", "after"]:
		for file: String in _pictures(side):
			if file.begins_with(id + "_") and _id_of(file) == id:
				names[file] = true
	var pixels: float = 0.0
	var strips: Array[Array] = []
	for file: String in names:
		var a: Image = _picture("before", file)
		var b: Image = _picture("after", file)
		pixels = maxf(pixels, _difference(a, b))
		strips.append([a, b, file.get_basename().trim_prefix(id + "_").replace("_", ", ")])
	var changed: bool = _print_of(before, id) != _print_of(after, id)
	if not changed and pixels == 0.0:
		return {}
	var row: Dictionary = {"id": id, "pixels": pixels, "before": _triangles(before, id), "after": _triangles(after, id),
			"name": (after.get(id, before.get(id)) as Dictionary)["name"]}
	if not strips.is_empty():
		await _save_sheet(tree, row, strips)
	return row


# Share of pixels that differ (1 when there is only one picture).
func _difference(a: Image, b: Image) -> float:
	if a == null or b == null or a.get_size() != b.get_size():
		return 1.0
	if a.get_data() == b.get_data():
		return 0.0
	var count: int = 0
	for y: int in a.get_height():
		for x: int in a.get_width():
			var d: Color = a.get_pixel(x, y) - b.get_pixel(x, y)
			if maxf(absf(d.r), maxf(absf(d.g), absf(d.b))) > NOISE:
				count += 1
	return float(count) / (a.get_width() * a.get_height())


func _save_sheet(tree: SceneTree, row: Dictionary, strips: Array[Array]) -> void:
	var size: Vector2i = ((strips[0][0] if strips[0][0] != null else strips[0][1]) as Image).get_size()
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(size.x * 2 + 4, (size.y + BAR) * strips.size())
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var paper: ColorRect = ColorRect.new()
	paper.color = PAPER
	paper.size = view.size
	view.add_child(paper)
	for i: int in strips.size():
		for side: int in 2:
			var at: Vector2 = Vector2((size.x + 4) * side, (size.y + BAR) * i)
			var label: Label = Label.new()
			var count: int = row["after" if side == 1 else "before"]
			label.text = "%s  %s, %s  %s" % ["AFTER" if side == 1 else "BEFORE", row["name"], strips[i][2],
					"not in this version" if count < 0 else "%d triangles" % count]
			label.position = at + Vector2(10.0, 4.0)
			label.add_theme_font_size_override("font_size", 17)
			view.add_child(label)
			if strips[i][side] != null:
				var shown: TextureRect = TextureRect.new()
				shown.texture = ImageTexture.create_from_image(strips[i][side] as Image)
				shown.position = at + Vector2(0.0, BAR)
				view.add_child(shown)
	tree.root.add_child(view)
	for i: int in 3:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_jpg(_dir.path_join("%s.jpg" % row["id"]), 0.9)
	view.queue_free()


func _write_report(rows: Array[Dictionary], old_count: int, new_count: int, old_name: String, new_name: String, pictures: int) -> void:
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _is_new(b) and not _is_new(a))  # changes first
	var fresh: int = rows.filter(_is_new).size()
	var text: String = "# Before and after: %s to %s\n\n" % [old_name, new_name]
	text += "%d models before, %d after. %s\n" % [old_count, new_count,
			"No model changed." if rows.is_empty() else "%d changed, %d only in one version; the others are identical." % [rows.size() - fresh, fresh]]
	if pictures > 0:
		text += "%d pictures compared pixel by pixel.\n" % pictures
	if not rows.is_empty():
		text += "\n| Model | Triangles before | Triangles after | Pixels that differ | Picture |\n|---|---|---|---|---|\n"
	for row: Dictionary in rows:
		text += "| %s | %s | %s | %.1f%% | %s.jpg |\n" % [row["name"], _count(row["before"] as int), _count(row["after"] as int),
				(row["pixels"] as float) * 100.0, row["id"]]
	FileAccess.open(_dir.path_join("report.md"), FileAccess.WRITE).store_string(text)
	FileAccess.open(_dir.path_join("report.json"), FileAccess.WRITE).store_string(
			JSON.stringify({"before": old_name, "after": new_name, "models": new_count, "changed": rows}, "\t"))
	print(text)


# True for a model that only one of the versions has.
func _is_new(row: Dictionary) -> bool:
	return (row["before"] as int) < 0 or (row["after"] as int) < 0


func _count(triangles: int) -> String:
	return "not there" if triangles < 0 else str(triangles)


func _scan(side: String) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join(side + "/scan.json")))
	for e: Dictionary in list:
		out[str(e["id"])] = e
	return out


func _all_ids(before: Dictionary[String, Dictionary], after: Dictionary[String, Dictionary]) -> Array[String]:
	var both: Dictionary[String, Dictionary] = after.duplicate()
	both.merge(before)
	return both.keys()


func _print_of(scan: Dictionary[String, Dictionary], id: String) -> String:
	return str(scan[id]["print"]) if scan.has(id) else ""


func _triangles(scan: Dictionary[String, Dictionary], id: String) -> int:
	return roundi(scan[id]["triangles"] as float) if scan.has(id) else -1


func _pictures(side: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(_dir.path_join(side)):
		if file.ends_with(".png"):
			out.append(file)
	return out


func _picture(side: String, file: String) -> Image:
	var path: String = _dir.path_join(side).path_join(file)
	return Image.load_from_file(path) if FileAccess.file_exists(path) else null


# "<id>_<view>_<time>.png" -> id.
func _id_of(file: String) -> String:
	return file.get_basename().rsplit("_", true, 2)[0]
