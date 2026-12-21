class_name MuseumTickets
extends Node
## Museum visitors (Ticket Booth, Gift Shop, Penguin Tour Guide): at each
## fresh sunrise the host pays the team stat museum_tickets dollars for every
## kind of find on show (regular and giant). Nothing to save: it only reacts
## to the clock. Changes money only through EconomyService.host_add_money.
## Must NOT pay on a load, a join or a cheat that jumps the clock.

## Every PC: the museum paid `amount` this morning (the host's message goes to everyone).
signal paid(amount: int)

var _collection: CollectionService = null


## Listens to the clock. Call once from the level.
func bind(clock: DayNightService, collection: CollectionService) -> void:
	name = "MuseumTickets"
	_collection = collection
	clock.day_started.connect(func(_day: int, fresh: bool) -> void:
		if fresh and Net.is_host():
			_apply_pay())


## Dollars the museum would pay at the next sunrise.
func todays_takings() -> int:
	if GameSession.upgrades == null or _collection == null:
		return 0
	var per_kind: float = GameSession.upgrades.get_stat(StatIds.MUSEUM_TICKETS, 0.0)
	var on_show: int = _collection.regular_progress().x + _collection.giant_progress().x
	return roundi(per_kind * on_show)


## HOST ONLY. The only place ticket money is paid.
func _apply_pay() -> void:
	var amount: int = todays_takings()
	if amount <= 0:
		return
	GameSession.economy.host_add_money(amount, &"museum_tickets")
	for peer: int in Net.get_peers():
		Net.notify_peer(peer, "Museum visitors bought tickets: %s" % Format.money(amount))
	paid.emit(amount)
