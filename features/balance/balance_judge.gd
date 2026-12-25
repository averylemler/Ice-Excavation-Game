class_name BalanceJudge
extends RefCounted
## Turns simulated playthroughs into rule verdicts for the scorecard. Every
## BalanceRule names one measure below; a measure gives a value per ice layer
## or one for the whole game, plus the numbers behind it. Must NOT simulate
## anything, change data or know the page.

enum Verdict { NO_DATA, PASS, WARN, FAIL }

const VERDICT_NAMES: PackedStringArray = ["none", "pass", "warn", "fail"]
## Seconds in a layer (summed over a style's pits) below which its rates say nothing.
const LEAST_SECONDS: float = 120.0

## Measure -> the function that works it out. Each returns Array[Dictionary]
## {"value": float (NAN = no data), "note": String}, per layer or a single one.
var measures: Dictionary[StringName, Callable] = {
	&"reach_layer": _reach_layer, &"best_style_lead": _best_style_lead, &"worst_style_share": _worst_style_share,
	&"machine_share": _machine_share, &"walking_share": _walking_share, &"longest_wait": _longest_wait,
	&"find_share": _find_share, &"find_skips": _find_skips, &"first_upgrade": _first_upgrade,
	&"first_find": _first_find, &"all_finds": _all_finds, &"depth_in_hour": _depth_in_hour,
	&"tool_step": _tool_step, &"rush": _rush, &"town_done": _town_done, &"money_matters": _money_matters,
	&"first_helper": _first_helper}

var _world: BalanceWorld = null
var _styles: Array[BalanceStyle] = []
var _runs: Dictionary[StringName, Array] = {}  # style id -> Array of BalanceRun


## The playthroughs to judge: style id -> its BalanceRuns.
func setup(world: BalanceWorld, styles: Array[BalanceStyle], runs: Dictionary[StringName, Array]) -> void:
	_world = world
	_styles = styles
	_runs = runs


## One entry per layer (or one): {"value", "note", "verdict": Verdict}.
func judge(rule: BalanceRule) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(measures[rule.measure].call() as Array)
	for i: int in out.size():
		out[i]["verdict"] = verdict_of(rule, i, out[i]["value"] as float)
	return out


## Pass inside low..high, warn inside warn_low..warn_high, else fail.
static func verdict_of(rule: BalanceRule, index: int, value: float) -> Verdict:
	if is_nan(value) or index >= rule.low.size() or is_nan(rule.low[index]):
		return Verdict.NO_DATA
	if value >= rule.low[index] and value <= rule.high[index]:
		return Verdict.PASS
	if value >= rule.warn_low[index] and value <= rule.warn_high[index]:
		return Verdict.WARN
	return Verdict.FAIL


## Middle value of `values` (NAN if empty).
static func median(values: Array[float]) -> float:
	if values.is_empty():
		return NAN
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	var half: int = sorted.size() / 2
	return sorted[half] if sorted.size() % 2 == 1 else (sorted[half - 1] + sorted[half]) * 0.5


## Dollars an hour `style` earns while `layer` is its deepest, over all its pits (NAN if barely there).
func dollars_per_hour(style: StringName, layer: int, only_crew: bool = false) -> float:
	var dollars: float = 0.0
	var seconds: float = 0.0
	for run: BalanceRun in _runs[style]:
		seconds += run.layer_seconds[layer]
		for kind: int in run.layer_income[layer].size():
			if not only_crew or kind == BalanceRun.Income.CREW:
				dollars += run.layer_income[layer][kind]
	return dollars / seconds * 3600.0 if seconds >= LEAST_SECONDS else NAN


## Hours until `style` first digs in `layer`, one per pit that got there.
func hours_to(style: StringName, layer: int) -> Array[float]:
	var out: Array[float] = []
	for run: BalanceRun in _runs[style]:
		if run.layer_reached[layer] >= 0.0:
			out.append(run.layer_reached[layer] / 3600.0)
	return out


# One value per layer from `per_layer`(layer) -> [value, note].
func _layers(per_layer: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for layer: int in _world.pit.layers.size():
		var got: Array = per_layer.call(layer)
		out.append({"value": got[0], "note": got[1]})
	return out


# The middle of `value`(run) over the runs of `styles`, listing each style.
# Values below 0 mean "never happened" and are left out.
func _middle(value: Callable, styles: Array[BalanceStyle], format: String) -> Array[Dictionary]:
	var all: Array[float] = []
	var parts: PackedStringArray = PackedStringArray()
	for style: BalanceStyle in styles:
		var mine: Array[float] = []
		for run: BalanceRun in _runs[style.id]:
			var got: float = value.call(run)
			if got >= 0.0:
				mine.append(got)
		all.append_array(mine)
		parts.append("%s %s" % [style.display_name, "never" if mine.is_empty() else format % median(mine)])
	return [{"value": median(all), "note": ", ".join(parts)}]


func _finders() -> Array[BalanceStyle]:
	return _styles.filter(func(s: BalanceStyle) -> bool: return s.digs_finds)


func _reach_layer() -> Array[Dictionary]:
	return _layers(func(layer: int) -> Array:
		var all: Array[float] = []
		for style: BalanceStyle in _styles:
			all.append_array(hours_to(style.id, layer))
		return [median(all), "" if all.is_empty() else "Fastest pit %.1f h, slowest %.1f h." % [all.min(), all.max()]])


# Only styles that dig finds: one that skips them reaches a layer sooner and
# with less gear, so its rate there doesn't compare (P4 judges that style).
# [best style's $/hour, its name, every other style's $/hour, the lowest's name].
func _rates(layer: int) -> Array:
	var best: float = -1.0
	var names: PackedStringArray = ["", ""]
	var rates: Array[float] = []
	for style: BalanceStyle in _finders():
		var rate: float = dollars_per_hour(style.id, layer)
		if is_nan(rate):
			continue
		if rate > best:
			best = rate
			names[0] = style.display_name
		if rates.is_empty() or rate < rates.min():
			names[1] = style.display_name
		rates.append(rate)
	rates.erase(best)
	return [best, names[0], rates, names[1]]


func _best_style_lead() -> Array[Dictionary]:
	return _layers(func(layer: int) -> Array:
		var got: Array = _rates(layer)
		var others: Array[float] = got[2]
		return [NAN, ""] if others.is_empty() else [(got[0] as float) / median(others), "%s earns the most here." % got[1]])


func _worst_style_share() -> Array[Dictionary]:
	return _layers(func(layer: int) -> Array:
		var got: Array = _rates(layer)
		var others: Array[float] = got[2]
		return [NAN, ""] if others.is_empty() else [100.0 * (others.min() as float) / (got[0] as float), "%s earns the least, %s the most." % [got[3], got[1]]])


func _machine_share() -> Array[Dictionary]:
	return _layers(func(layer: int) -> Array:
		var most: float = NAN
		var parts: PackedStringArray = PackedStringArray()
		for id: StringName in [&"bears", &"robots"]:
			var share: float = 100.0 * dollars_per_hour(id, layer, true) / dollars_per_hour(id, layer)
			if not is_nan(share):
				most = share if is_nan(most) else maxf(most, share)
				parts.append("%s %.0f%%" % [id, share])
		return [most, "Share of all income: %s." % ", ".join(parts)])


func _walking_share() -> Array[Dictionary]:
	return _layers(func(layer: int) -> Array:
		var walked: float = 0.0
		var total: float = 0.0
		for style: BalanceStyle in _styles:
			for run: BalanceRun in _runs[style.id]:
				walked += run.layer_travel[layer]
				total += run.layer_seconds[layer]
		return [100.0 * walked / total if total >= LEAST_SECONDS else NAN, "Walking, climbing, pressing and selling, all styles together."])


func _longest_wait() -> Array[Dictionary]:
	return _layers(func(layer: int) -> Array:
		var waits: Array[float] = []
		var worst: float = 0.0
		var what: String = ""
		for style: BalanceStyle in _styles:
			for run: BalanceRun in _runs[style.id]:
				var last: float = 0.0
				var longest: float = -1.0
				for bought: Dictionary in run.purchases:
					var gap: float = ((bought["t"] as float) - last) / 60.0
					last = bought["t"]
					if bought["layer"] == layer and gap > longest:
						longest = gap
						if gap > worst:
							worst = gap
							what = "%s, waiting for %s" % [style.display_name, _title(bought["id"] as StringName)]
				if longest >= 0.0:
					waits.append(longest)
		return [median(waits), "" if what == "" else "Longest of all: %.0f min (%s)." % [worst, what]])


func _find_share() -> Array[Dictionary]:
	return _layers(func(layer: int) -> Array:
		var finds: float = 0.0
		var ice: float = 0.0
		for style: BalanceStyle in _finders():
			for run: BalanceRun in _runs[style.id]:
				finds += run.layer_income[layer][BalanceRun.Income.FINDS]
				ice += run.layer_income[layer][BalanceRun.Income.ICE]
		return [100.0 * finds / (finds + ice) if finds + ice > 0.0 else NAN, "Finds paid %s, dug ice %s, over all pits." % [Format.money(roundi(finds)), Format.money(roundi(ice))]])


# Biggest find in the layer's pool against the tool the next layer needs.
func _find_skips() -> Array[Dictionary]:
	return _layers(func(layer: int) -> Array:
		if layer + 1 >= _world.pit.layers.size():
			return [NAN, ""]
		var best: SpecimenDefinition = null
		for def: SpecimenDefinition in _world.pit.layers[layer].find_pool:
			if best == null or def.base_bonus > best.base_bonus:
				best = def
		var tool: ToolDefinition = ToolCatalog.get_tier(_world.pit.layers[layer + 1].min_tool_tier)
		var price: int = _world.upgrades[StringName("tool_" + tool.id)].cost
		return [float(best.base_bonus) / price, "%s pays %s; the next tool, %s, costs %s." % [
			best.display_name, Format.money(best.base_bonus), tool.display_name, Format.money(price)]])


func _first_upgrade() -> Array[Dictionary]:
	return _middle(func(run: BalanceRun) -> float:
		return -1.0 if run.purchases.is_empty() else (run.purchases[0]["t"] as float) / 60.0, _styles, "%.1f min")


func _first_find() -> Array[Dictionary]:
	return _middle(func(run: BalanceRun) -> float:
		return -1.0 if run.find_times.is_empty() else run.find_times[0] / 60.0, _finders(), "%.0f min")


func _all_finds() -> Array[Dictionary]:
	return _middle(func(run: BalanceRun) -> float: return run.all_finds_time / 3600.0, _finders(), "%.1f h")


func _depth_in_hour() -> Array[Dictionary]:
	return _middle(func(run: BalanceRun) -> float:
		return -1.0 if run.samples.size() < 12 else run.samples[11][1], _styles, "%.1f m")


func _tool_step() -> Array[Dictionary]:
	var worst: float = INF
	var note: String = ""
	var before: ToolDefinition = null
	for tool: ToolDefinition in ToolCatalog.get_ladder():
		if before != null:
			var step: float = kept_per_second(tool) / kept_per_second(before)
			if step < 0.995:
				note += "%s keeps %.2fx as much ice per second as the %s. " % [tool.display_name, step, before.display_name]
			worst = minf(worst, step)
		before = tool
	return [{"value": snappedf(worst, 0.01), "note": note}]


## Litres a second `tool` puts in the pack without upgrades.
func kept_per_second(tool: ToolDefinition) -> float:
	return _world.chip_litres[tool.id] / (1.0 if tool.cuts_lines() else tool.swing_cooldown) * tool.pack_share


func _rush() -> Array[Dictionary]:
	var rushed: Array[float] = []
	for style: BalanceStyle in _styles:
		if not style.digs_finds:
			for run: BalanceRun in _runs[style.id]:
				rushed.append(run.claimed_time / 3600.0)
	var full: float = _all_finds()[0]["value"]
	return [{"value": 100.0 * median(rushed) / full, "note": "Straight to the final find: %.1f h. Every find: %.1f h." % [median(rushed), full]}]


func _town_done() -> Array[Dictionary]:
	return _middle(func(run: BalanceRun) -> float:
		return 100.0 * run.town_done_time / run.time if run.town_done_time >= 0.0 else 100.0, _finders(), "%.0f%%")


func _money_matters() -> Array[Dictionary]:
	return _middle(func(run: BalanceRun) -> float:
		return 100.0 * run.rich_time / run.time if run.rich_time >= 0.0 else 100.0, _styles, "%.0f%%")


func _first_helper() -> Array[Dictionary]:
	var helpers: Array[BalanceStyle] = _styles.filter(func(s: BalanceStyle) -> bool: return s.want(&"automation", "Bears") + s.want(&"automation", "Robots") > 0.0)
	return _middle(func(run: BalanceRun) -> float:
		for bought: Dictionary in run.purchases:
			if bought["id"] == BalanceShop.BEAR or bought["id"] == _world.automation.robot_upgrades[0]:
				return (bought["t"] as float) / 60.0
		return -1.0, helpers, "%.0f min")


func _title(id: StringName) -> String:
	return _world.upgrades[id].display_name if _world.upgrades.has(id) else "a bear"
