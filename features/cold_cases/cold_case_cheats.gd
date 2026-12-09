class_name ColdCaseCheats
## Console commands for cold cases. Registered by the pit level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, cases: ColdCaseService, collection: CollectionService) -> void:
	console.register(&"case_close", "case_close <case id>: put every find of a case in the museum (pays it)",
		func(args: PackedStringArray) -> String:
			if not Net.is_host() or args.is_empty():
				return "host only; usage case_close lost_expedition"
			for case: ColdCaseDefinition in cases.all_cases():
				if case.id == StringName(args[0]):
					for id: StringName in case.find_ids:
						collection.host_collect(id)
					return "%s closed: %s" % [case.title, cases.is_closed(case)]
			return "no case '%s'" % args[0])
	console.register(&"cases", "List the cold cases and how many finds each has",
		func(_args: PackedStringArray) -> String:
			return "\n".join(cases.debug_lines()))
