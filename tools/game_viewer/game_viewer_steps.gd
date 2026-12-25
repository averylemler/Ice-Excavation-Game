extends RefCounted
## Dev tool: puts the game's data (GameViewerData), the gaps found in it
## (GameViewerChecks) and pictures (GameViewerPictures) into page.html and
## saves the result as one file. Started by tools/game_viewer.gd.
## Must NOT change any game data.

const PAGE: String = "res://tools/game_viewer/page.html"
const SLOT: String = "/*GAME_DATA*/null"


## Builds the page at `out_path`, then quits `tree`. `version` is shown in its footer.
func run(tree: SceneTree, out_path: String, version: String) -> void:
	var config: GameViewerConfig = load(GameViewerConfig.PATH) as GameViewerConfig
	var source: GameViewerData = GameViewerData.new()
	var data: Dictionary = source.collect()
	data["checks"] = GameViewerChecks.new(source, config).run()
	data["version"] = version
	data["built"] = Time.get_date_string_from_system()
	data["pictures"] = await GameViewerPictures.new(config).render(tree, source)
	var page: String = FileAccess.get_file_as_string(PAGE)
	if not page.contains(SLOT):
		push_error("page.html has no %s" % SLOT)
		tree.quit(1)
		return
	# "</" inside the data would end the page's script early.
	page = page.replace(SLOT, JSON.stringify(data).replace("</", "<\\/"))
	var file: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		push_error("can't write %s" % out_path)
		tree.quit(1)
		return
	file.store_string(page)
	file.close()
	print("game viewer: %d upgrades, %d finds, %d gaps -> %s (%d KB)" % [
			source.upgrades.size(), source.finds.size(), (data["checks"] as Array).size(), out_path, page.length() / 1024])
	tree.quit()
