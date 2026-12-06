class_name ResourceCatalog
## Loads every .tres in a data folder, so adding a new tool/upgrade is just
## adding a file. Works in exported builds too (handles .remap files).
## Must NOT contain game logic.


## Returns every resource in `dir` (non-recursive), sorted by file name.
static func load_all(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var files: PackedStringArray = ResourceLoader.list_directory(dir)
	files.sort()
	for file: String in files:
		if file.ends_with("/"):
			continue
		var res: Resource = ResourceLoader.load(dir.path_join(file))
		if res != null:
			out.append(res)
	return out
