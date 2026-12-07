class_name CollectionCheats
## Console commands for the find collection. Registered by the level.


## Adds this system's commands to the console.
static func register(console: CheatConsole, collection: CollectionService) -> void:
	console.register(&"collect_all", "Put every kind of find on the camp board",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			for def: SpecimenDefinition in collection.all_definitions():
				collection.host_collect(def.id)
			return "collected %d kinds" % collection.found_count())
	console.register(&"collect", "collect <find id>: put one find on the camp board",
		func(args: PackedStringArray) -> String:
			if not Net.is_host() or args.is_empty():
				return "host only; usage collect bone"
			collection.host_collect(StringName(args[0]))
			return "found %d kinds" % collection.found_count())
	console.register(&"collection_clear", "Empty the camp board (forget every find)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			collection.host_clear()
			return "board cleared")
