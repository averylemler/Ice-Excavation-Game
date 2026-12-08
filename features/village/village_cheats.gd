class_name VillageCheats
## Console commands for the polar bear's village. Registered by VillageSite.


## Adds this system's commands to the console.
static func register(console: CheatConsole, service: VillageService, view: VillageView, get_player: Callable) -> void:
	console.register(&"village_sell", "village_sell <litres> [layer 0-6]: count litres of ice sold to the bear (may build)",
		func(args: PackedStringArray) -> String:
			if not Net.is_host() or args.is_empty():
				return "host only; usage village_sell 500 3"
			service.host_add_sale(args[0].to_float(), args[1].to_int() if args.size() > 1 else 0)
			return "%d buildings, next %.0f / %.0f L" % [service.buildings.size(), service.toward, service.needed()])
	console.register(&"village_build", "village_build [count] [layer 0-6]: the bear builds right away",
		func(args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			var count: int = args[0].to_int() if args.size() > 0 else 1
			var grade: int = args[1].to_int() if args.size() > 1 else maxi(service.best_grade, 0)
			for i: int in maxi(count, 1):
				service.host_add_sale(service.needed() - service.toward, grade)
			return "%d buildings" % service.buildings.size())
	console.register(&"village_finish", "Finish every building now and send the bear home",
		func(_args: PackedStringArray) -> String:
			view.finish_all()
			return "done")
	console.register(&"village_clear", "Knock the whole village down (start over)",
		func(_args: PackedStringArray) -> String:
			if not Net.is_host():
				return "host only"
			service.host_clear()
			return "village cleared")
	console.register(&"village_visit", "Teleport to the middle of the village",
		func(_args: PackedStringArray) -> String:
			var player: PlayerController = get_player.call() as PlayerController
			if player == null:
				return "no player"
			player.teleport_to(view.layout().centre() + Vector3.UP * 0.2)
			return "in Bearville")
