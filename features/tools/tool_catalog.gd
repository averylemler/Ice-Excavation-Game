class_name ToolCatalog
## Finds ToolDefinitions by id. Tools are the .tres files in data/tools/.
## Must NOT contain game logic.

const TOOLS_DIR: String = "res://data/tools"

static var _cache: Dictionary[StringName, ToolDefinition] = {}


## Returns the tool with this id, or null (and logs) if there is none.
static func get_tool(id: StringName) -> ToolDefinition:
	if _cache.is_empty():
		for res: Resource in ResourceCatalog.load_all(TOOLS_DIR):
			var def: ToolDefinition = res as ToolDefinition
			if def != null:
				_cache[def.id] = def
	var tool: ToolDefinition = _cache.get(id, null)
	if tool == null:
		Log.warn(&"tools", "Unknown tool id '%s'" % id)
	return tool
