class_name GameViewerChecks
extends RefCounted
## Looks for gaps in the game's data for the game viewer page: prices out of
## step with their depth, layers where nothing opens, finds that pay oddly,
## letters that name the wrong depth. Each gap has a title, why it matters and
## the things it is about. A gap is a hint for the designer, not a bug by itself.
## Thresholds: GameViewerConfig. Must NOT change any data.

## How sure a gap is: BROKEN contradicts itself, LOOK is a likely balance gap,
## NOTE is only worth knowing.
const BROKEN: String = "broken"
const LOOK: String = "look"
const NOTE: String = "note"

const _NUMBERS: PackedStringArray = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
		"eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]

var _data: GameViewerData = null
var _config: GameViewerConfig = null
var _gaps: Array[Dictionary] = []


func _init(data: GameViewerData, config: GameViewerConfig) -> void:
	_data = data
	_config = config


## Every gap found, surest first: {level, title, why, items: [{kind, id, text}]}.
func run() -> Array[Dictionary]:
	_gaps.clear()
	_check_links()
	_check_letters()
	_check_depth_prices()
	_check_find_pay()
	_check_layers()
	_check_tool_packs()
	_check_price_jumps()
	_check_milestones()
	_check_notes()
	var order: PackedStringArray = [BROKEN, LOOK, NOTE]
	var sorted: Array[Dictionary] = []
	for level: String in order:
		sorted.append_array(_gaps.filter(func(g: Dictionary) -> bool: return g["level"] == level))
	return sorted


## The depth in metres a letter's text names ("eight metres or so"), or -1.
static func depth_in_text(text: String) -> float:
	var words: PackedStringArray = text.to_lower().replace("\n", " ").split(" ", false)
	for i: int in range(1, words.size()):
		if not ["metres", "m"].has(words[i].rstrip(".,!?")):
			continue
		var parts: PackedStringArray = words[i - 1].split("-")  # "twenty-five"
		var named: int = _NUMBERS.find(parts[0])
		if named > 0 and parts.size() == 2:
			named += maxi(_NUMBERS.find(parts[1]), 0)
		if named > 0:
			return named
		if words[i - 1].is_valid_float():
			return words[i - 1].to_float()
	return -1.0


# Things that can never be bought, dug or found.
func _check_links() -> void:
	var items: Array[Dictionary] = []
	for def: UpgradeDefinition in _data.upgrades:
		if def.requires != &"" and _data.upgrade(def.requires) == null:
			items.append(_item("upgrade", def.id, "needs \"%s\", which doesn't exist" % def.requires))
		if def.unlocks_tool != &"" and not _data.tools.any(func(t: ToolDefinition) -> bool: return t.id == def.unlocks_tool):
			items.append(_item("upgrade", def.id, "gives the tool \"%s\", which doesn't exist" % def.unlocks_tool))
	for tool: ToolDefinition in _data.tools:
		if not tool.starts_owned and not tool.coming_later and _data.tool_upgrade(tool.id) == null:
			items.append(_item("tool", tool.id, "%s isn't sold in the shop" % tool.display_name))
	for find: SpecimenDefinition in _data.finds:
		if not find.is_final and _data.find_layers(find.id).is_empty() and not _data.in_mounds(find.id):
			items.append(_item("find", find.id, "is in no layer, so it never turns up"))
	for case: ColdCaseDefinition in _data.cases:
		for id: StringName in case.find_ids:
			if not _data.finds.any(func(f: SpecimenDefinition) -> bool: return f.id == id):
				items.append(_item("case", case.id, "%s needs \"%s\", which doesn't exist" % [case.title, id]))
	_add(BROKEN, "Can't be reached in the game", "Something these need is missing, so players can never get them.", items)


func _check_letters() -> void:
	var items: Array[Dictionary] = []
	for letter: RumorLetter in _data.rumors:
		if letter.trigger != RumorLetter.Trigger.LAYER_REACHED:
			continue
		var said: float = depth_in_text(letter.body)
		var top: float = _data.layer_top(letter.layer)
		var bottom: float = top + _data.pit.layers[letter.layer].thickness
		if said >= 0.0 and (said < floorf(top) or said > ceilf(bottom)):
			items.append(_item("layer", str(letter.layer), "\"%s\" says %.0f m, but %s is %.0f to %.0f m down" % [
					letter.title, said, _data.pit.layers[letter.layer].display_name, top, bottom]))
	_add(BROKEN, "Letters name the wrong depth", "The rumor letters give players a depth to dig to, and it doesn't match the pit.", items)


func _check_depth_prices() -> void:
	var dear: Array[Dictionary] = []
	var cheap: Array[Dictionary] = []
	for def: UpgradeDefinition in _data.upgrades:
		var lock: int = _data.lock_layer(def)
		if def.hidden or lock < 0:
			continue
		var fits: int = _data.price_layer(def.cost)
		if absi(fits - lock) < _config.layers_out_of_step:
			continue
		var text: String = "%s, opens in %s, priced like %s" % [Format.money(def.cost), _layer_name(lock), _layer_name(fits)]
		(dear if fits > lock else cheap).append(_item("upgrade", def.id, text))
	_add(LOOK, "Too expensive for the depth that unlocks them",
			"Players see these unlock, but the price fits ice at least %d layers deeper. A lower price or a deeper unlock would close the gap." % _config.layers_out_of_step, dear)
	_add(LOOK, "Too cheap for the depth that unlocks them",
			"By the time these unlock, the price is small change. A higher price or a shallower unlock would close the gap.", cheap)


func _check_find_pay() -> void:
	var high: Array[Dictionary] = []
	var low: Array[Dictionary] = []
	for find: SpecimenDefinition in _data.finds:
		var layers: Array[int] = _data.find_layers(find.id)
		if layers.is_empty():
			continue
		var usual: float = _middle_pay(layers[0])
		var text: String = "%s in %s, where the middle find pays %s" % [
				Format.money(find.base_bonus), _layer_name(layers[0]), Format.money(roundi(usual))]
		if find.base_bonus > usual * _config.find_pay_factor:
			high.append(_item("find", find.id, text))
		elif find.base_bonus < usual / _config.find_pay_factor:
			low.append(_item("find", find.id, text))
	_add(LOOK, "Finds that pay far more than their layer", "One lucky dig can pay for most of the tool ladder and skip the early game.", high)
	_add(NOTE, "Finds that pay far less than their layer", "Digging one out carefully is hardly worth the time at that depth.", low)


func _check_layers() -> void:
	var quiet: Array[Dictionary] = []
	for i: int in range(1, _data.pit.layers.size()):
		var opens: bool = _data.upgrades.any(func(d: UpgradeDefinition) -> bool: return not d.hidden and _data.lock_layer(d) == i)
		var marked: bool = Array(_data.milestones.depths).any(func(m: float) -> bool: return absf(m - _data.layer_top(i)) <= _config.depth_match)
		if opens and marked:
			continue
		var missing: String = "no milestone and no upgrade opens" if not opens and not marked else \
				("a milestone, but no upgrade opens" if marked else "upgrades open, but there's no milestone")
		quiet.append(_item("layer", str(i), "%.0f m down: %s" % [_data.layer_top(i), missing]))
	_add(LOOK, "Layers with nothing to celebrate", "Reaching new ice should feel like progress, with a milestone and something new to buy.", quiet)


func _check_tool_packs() -> void:
	var items: Array[Dictionary] = []
	for tool: ToolDefinition in _data.tools:
		var def: UpgradeDefinition = _data.tool_upgrade(tool.id)
		if def == null or tool.melts:
			continue
		var layer: int = _data.price_layer(def.cost)
		var packs: float = _data.packs_to_pay(def.cost, layer)
		if packs > _config.max_tool_packs:
			items.append(_item("upgrade", def.id, "%s is about %.0f full packs of %s" % [Format.money(def.cost), packs, _layer_name(layer)]))
	_add(LOOK, "Digging tools that take long to save for",
			"Counted in full packs sold by hand. Finds, bears, robots and price upgrades shorten it.", items)


func _check_price_jumps() -> void:
	var jumps: Array[Dictionary] = []
	var drops: Array[Dictionary] = []
	for def: UpgradeDefinition in _data.upgrades:
		var before: UpgradeDefinition = _data.upgrade(def.requires)
		if before == null or before.cost <= 0 or before.category != def.category:
			continue
		var times: float = float(def.cost) / before.cost
		if times > _config.max_price_jump:
			jumps.append(_item("upgrade", def.id, "%s, %.0f times %s (%s)" % [Format.money(def.cost), times, before.display_name, Format.money(before.cost)]))
		elif times < 1.0:
			drops.append(_item("upgrade", def.id, "%s, cheaper than %s (%s) before it" % [Format.money(def.cost), before.display_name, Format.money(before.cost)]))
	_add(LOOK, "Big price jumps inside a path", "The next card costs over %.0f times the one before it, so the path stalls. A step in between would fill it." % _config.max_price_jump, jumps)
	_add(NOTE, "Next step costs less than the one before", "Usually prices climb along a path.", drops)


func _check_milestones() -> void:
	var unnamed: Array[Dictionary] = []
	var early: Array[Dictionary] = []
	for def: UpgradeDefinition in _data.upgrades:
		if def.hidden or def.min_depth <= 0.0:
			continue
		var nearest: int = 0
		for i: int in _data.milestones.depths.size():
			if absf(_data.milestones.depths[i] - def.min_depth) < absf(_data.milestones.depths[nearest] - def.min_depth):
				nearest = i
		var depth: float = _data.milestones.depths[nearest]
		if absf(depth - def.min_depth) > _config.depth_match:
			early.append(_item("upgrade", def.id, "opens at %.1f m, with no milestone there" % def.min_depth))
		elif not _names(_data.milestones.unlocks[nearest], def.display_name):
			unnamed.append(_item("upgrade", def.id, "opens at %.0f m, not on the \"%s\" card" % [def.min_depth, _data.milestones.titles[nearest]]))
	_add(LOOK, "Unlocks the milestone card doesn't mention", "Players reach the depth, but the card that celebrates it never says these opened.", unnamed)
	_add(NOTE, "Unlock depths with no milestone", "These open quietly between milestones.", early)


func _check_notes() -> void:
	var later: Array[Dictionary] = []
	for tool: ToolDefinition in _data.tools:
		if tool.coming_later:
			later.append(_item("tool", tool.id, "%s is shown as coming later" % tool.display_name))
	for i: int in _data.milestones.unlocks.size():
		if _data.milestones.unlocks[i].to_lower().contains("coming later"):
			later.append(_item("layer", str(_data.layer_at(_data.milestones.depths[i])), "The %.0f m milestone promises: %s" % [_data.milestones.depths[i], _data.milestones.unlocks[i]]))
	_add(NOTE, "Promised but not built", "The game already tells players about these.", later)
	var loose: Array[Dictionary] = []
	for find: SpecimenDefinition in _data.finds:
		if not find.is_final and not _data.cases.any(func(c: ColdCaseDefinition) -> bool: return c.find_ids.has(find.id)):
			loose.append(_item("find", find.id, ""))
	_add(NOTE, "Finds in no cold case", "Good candidates for the next cases.", loose)


func _middle_pay(layer: int) -> float:
	var pays: Array[int] = []
	pays.assign(_data.pit.layers[layer].find_pool.map(func(d: SpecimenDefinition) -> int: return d.base_bonus))
	pays.sort()
	var half: int = pays.size() / 2
	return pays[half] if pays.size() % 2 == 1 else (pays[half - 1] + pays[half]) / 2.0


# True if `text` names `title`, in singular or plural ("Conveyor Belts" names "Conveyor Belt ...").
func _names(text: String, title: String) -> bool:
	return text.to_lower().contains(title.to_lower().trim_suffix("s"))


func _layer_name(index: int) -> String:
	return _data.pit.layers[index].display_name


func _item(kind: String, id: String, text: String) -> Dictionary:
	return {"kind": kind, "id": id, "text": text}


func _add(level: String, title: String, why: String, items: Array[Dictionary]) -> void:
	if not items.is_empty():
		_gaps.append({"level": level, "title": title, "why": why, "items": items})
