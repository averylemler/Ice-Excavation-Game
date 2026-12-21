class_name ToolRackCheats
## Console commands for the tool rack. Registered by the level (PitSiteToolRack).


## Adds this system's commands to the console.
static func register(console: CheatConsole, rack: ToolRackService, panel: ToolRackPanel) -> void:
	console.register(&"rack_store", "Hang a tool on the tool rack: rack_store <tool id>",
		func(args: PackedStringArray) -> String:
			return _run(args, rack.request_store))
	console.register(&"rack_take", "Take a tool off the tool rack: rack_take <tool id>",
		func(args: PackedStringArray) -> String:
			return _run(args, rack.request_take))
	console.register(&"tool_sell", "Sell a tool back to the tool shop: tool_sell <tool id>",
		func(args: PackedStringArray) -> String:
			return _run(args, rack.request_sell))
	console.register(&"tool_delete", "Throw a tool away (no money back): tool_delete <tool id>",
		func(args: PackedStringArray) -> String:
			return _run(args, rack.request_delete))
	console.register(&"rack_open", "Open the tool rack screen",
		func(_args: PackedStringArray) -> String:
			panel.open()
			return "\n".join(panel.describe()))


static func _run(args: PackedStringArray, request: Callable) -> String:
	if args.is_empty():
		return "needs a tool id (see the Tool rack panel in F3)"
	request.call(StringName(args[0]))
	return "asked; see the message line"
