class_name ToolCatalog
## Finds ToolDefinitions by id. Tools are the .tres files in data/tools/.
## Must NOT contain game logic.

const TOOLS_DIR: String = "res://data/tools"

static var _cache: Dictionary[StringName, ToolDefinition] = {}


## Every usable tool, sorted by tier (toothpick first).
static func get_all() -> Array[ToolDefinition]:
	return _sorted(false)


## Future tools shown in the tech tree only, sorted by tier.
static func get_coming_later() -> Array[ToolDefinition]:
	return _sorted(true)


static func _sorted(later: bool) -> Array[ToolDefinition]:
	_load()
	var list: Array[ToolDefinition] = []
	list.assign(_cache.values().filter(func(t: ToolDefinition) -> bool: return t.coming_later == later))
	list.sort_custom(func(a: ToolDefinition, b: ToolDefinition) -> bool: return a.tier < b.tier)
	return list


## The cheapest usable tool of at least this tier, or null (pit messages:
## "you need a Steel Pickaxe").
static func get_tier(tier: int) -> ToolDefinition:
	for tool: ToolDefinition in get_all():
		if tool.tier >= tier:
			return tool
	return null


## Returns the tool with this id, or null (and logs) if there is none.
static func get_tool(id: StringName) -> ToolDefinition:
	_load()
	var tool: ToolDefinition = _cache.get(id, null)
	if tool != null and tool.coming_later:
		return null  # not usable yet
	if tool == null:
		Log.warn(&"tools", "Unknown tool id '%s'" % id)
	return tool


static func _load() -> void:
	if not _cache.is_empty():
		return
	for res: Resource in ResourceCatalog.load_all(TOOLS_DIR):
		var def: ToolDefinition = res as ToolDefinition
		if def != null:
			_cache[def.id] = def
