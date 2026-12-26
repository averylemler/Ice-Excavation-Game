extends RefCounted
## The work of tools/balance_scorecard.gd: measure, play, judge, write.
## Must NOT change game data.

const STYLES_DIR: String = "res://data/balance/styles"
const RULES_DIR: String = "res://data/balance/rules"
const TEMPLATE: String = "res://tools/balance/scorecard_page.html"
const OUT_DIR: String = "res://docs/balance"
const DATA_MARK: String = "/*SCORECARD_DATA*/null"
## The game's own fonts, put inside the page so it works as a single file.
const FONTS: Dictionary[String, String] = {"/*FONT_TITLE*/": "res://assets/fonts/LilitaOne-Regular.ttf",
	"/*FONT_BODY*/": "res://assets/fonts/Quicksand-Variable.ttf"}
## Runs kept in the history file.
const KEEP_RUNS: int = 60

var _world: BalanceWorld = BalanceWorld.new()
var _styles: Array[BalanceStyle] = []
var _rules: Array[BalanceRule] = []


## Does everything; returns the exit code. User arguments: the commit and
## the date to file this run under, then an optional label.
func run(tree: SceneTree) -> int:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var started: int = Time.get_ticks_msec()
	_world.setup(tree.root)
	for res: Resource in ResourceCatalog.load_all(STYLES_DIR):
		_styles.append(res as BalanceStyle)
	_styles.sort_custom(func(a: BalanceStyle, b: BalanceStyle) -> bool: return a.order < b.order)
	for res: Resource in ResourceCatalog.load_all(RULES_DIR):
		_rules.append(res as BalanceRule)
	print("measured the ice in %.0f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	var players: Array[Dictionary] = [_players("Focused", 1.0), _players("Relaxed", _world.assumed.relaxed_slowness)]
	var entry: Dictionary = {"commit": args[0] if args.size() > 0 else "", "date": args[1] if args.size() > 1 else "",
		"label": args[2] if args.size() > 2 else "", "players": players}
	var history: Array = _read_history()
	# The same commit run again replaces its old entry.
	history = history.filter(func(old: Dictionary) -> bool: return old["commit"] != entry["commit"])
	history.append(entry)
	history = history.slice(maxi(0, history.size() - KEEP_RUNS))
	_write(OUT_DIR + "/history.json", JSON.stringify(history, "", true) + "\n")
	var page: Dictionary = {"history": history, "layers": _layer_facts(), "styles": _style_facts(),
		"rules": _rule_facts(), "tools": _tool_facts(), "guesses": _guess_facts(), "pits": _world.assumed.pits_per_style,
		"slowness": _world.assumed.relaxed_slowness}
	var html: String = FileAccess.get_file_as_string(TEMPLATE)
	for mark: String in FONTS:
		html = html.replace(mark, Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(FONTS[mark])))
	_write(OUT_DIR + "/scorecard.html", html.replace(DATA_MARK, JSON.stringify(page, "", true).replace("</", "<\\/")))
	print("scorecard written in %.0f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	return 0


# Every style in every pit at one pace, judged.
func _players(title: String, slowness: float) -> Dictionary:
	var runs: Dictionary[StringName, Array] = {}
	for style: BalanceStyle in _styles:
		var mine: Array[BalanceRun] = []
		for i: int in _world.assumed.pits_per_style:
			mine.append(BalancePlayer.new().play(_world, style, _world.assumed.first_seed + i, slowness))
		runs[style.id] = mine
	var judge: BalanceJudge = BalanceJudge.new()
	judge.setup(_world, _styles, runs)
	var verdicts: Dictionary = {}
	print("\n== %s player" % title)
	for rule: BalanceRule in _rules:
		var cells: Array = []
		var line: PackedStringArray = PackedStringArray()
		for cell: Dictionary in judge.judge(rule):
			var value: float = cell["value"]
			var verdict: int = cell["verdict"]
			cells.append({"value": null if is_nan(value) or is_inf(value) else snappedf(value, 0.01),
				"verdict": BalanceJudge.VERDICT_NAMES[verdict], "note": cell["note"]})
			line.append("%s %.2f" % [BalanceJudge.VERDICT_NAMES[verdict], value])
		verdicts[rule.id] = cells
		print("%s %s: %s" % [rule.id, rule.title, " | ".join(line)])
	return {"name": title, "grid": _grid(judge, runs), "rules": verdicts}


# Per layer, per style: dollars an hour, hours to get there, pits that did.
func _grid(judge: BalanceJudge, runs: Dictionary[StringName, Array]) -> Array:
	var out: Array = []
	for layer: int in _world.pit.layers.size():
		var row: Dictionary = {}
		for style: BalanceStyle in _styles:
			var hours: Array[float] = judge.hours_to(style.id, layer)
			var rate: float = judge.dollars_per_hour(style.id, layer)
			row[style.id] = {"rate": null if is_nan(rate) else roundi(rate), "pits": hours.size(),
				"hours": null if hours.is_empty() else snappedf(BalanceJudge.median(hours), 0.01),
				"from": null if hours.is_empty() else snappedf(hours.min() as float, 0.01),
				"to": null if hours.is_empty() else snappedf(hours.max() as float, 0.01),
				"earned": _shares(runs[style.id], layer)}
		out.append(row)
	return out


# Percent of the layer's income from dug ice, finds, the crew and the rest.
func _shares(runs: Array, layer: int) -> Array[int]:
	var sums: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var total: float = 0.0
	for run: BalanceRun in runs:
		for kind: int in sums.size():
			sums[kind] += run.layer_income[layer][kind]
			total += run.layer_income[layer][kind]
	var out: Array[int] = []
	for sum: float in sums:
		out.append(roundi(100.0 * sum / total) if total > 0.0 else 0)
	return out


func _layer_facts() -> Array:
	var out: Array = []
	for i: int in _world.pit.layers.size():
		var layer: PitLayer = _world.pit.layers[i]
		out.append({"name": layer.display_name, "from": roundi(_world.layer_top_depth(i)),
			"hard": layer.hardness, "to": roundi(_world.layer_top_depth(i) + layer.thickness), "tool": ToolCatalog.get_tier(layer.min_tool_tier).display_name})
	return out


func _style_facts() -> Array:
	return _styles.map(func(s: BalanceStyle) -> Dictionary: return {"id": s.id, "name": s.display_name, "blurb": s.blurb})


func _rule_facts() -> Array:
	return _rules.map(func(r: BalanceRule) -> Dictionary:
		return {"id": r.id, "title": r.title, "why": r.why, "source": r.source, "unit": r.unit, "measure": r.measure,
			"low": _numbers(r.low), "high": _numbers(r.high)})


func _numbers(list: PackedFloat32Array) -> Array:
	return Array(list).map(func(v: float) -> Variant: return null if is_nan(v) else snappedf(v, 0.01))


func _tool_facts() -> Array:
	var judge: BalanceJudge = BalanceJudge.new()
	judge.setup(_world, _styles, {})
	return ToolCatalog.get_ladder().map(func(t: ToolDefinition) -> Dictionary:
		var id: StringName = StringName("tool_" + t.id)
		return {"name": t.display_name, "price": _world.upgrades[id].cost if _world.upgrades.has(id) else 0,
			"kept": snappedf(judge.kept_per_second(t), 0.1), "saw": t.cuts_lines()})


# The guesses that matter most, in words.
func _guess_facts() -> Array:
	var g: BalanceConfig = _world.assumed
	return [
		{"text": "Swings a focused player makes, out of the most the tool allows", "value": "%d%%" % roundi(g.swing_share * 100.0)},
		{"text": "The same right beside a find", "value": "%d%%" % roundi(g.careful_swing_share * 100.0)},
		{"text": "Extra time per find to spot it, walk round it and send it off", "value": "%d s" % roundi(g.find_seconds)},
		{"text": "Extra digging while looking for a find, without a scanner", "value": "%d%%" % roundi(g.search_extra[0] * 100.0)},
		{"text": "Condition finds come out in", "value": "%d%%" % roundi(g.find_condition * 100.0)},
		{"text": "Time at the shop per visit", "value": "%d s" % roundi(g.shop_seconds)},
		{"text": "Compactor presses per trip", "value": str(g.compactor_presses)},
		{"text": "Size of the shaft a player digs", "value": "%s square m" % g.shaft_area}]


func _read_history() -> Array:
	var path: String = OUT_DIR + "/history.json"
	if not FileAccess.file_exists(path):
		return []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Array else []


func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
