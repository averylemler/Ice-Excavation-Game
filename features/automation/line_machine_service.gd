class_name LineMachineService
extends LineMachineList
## Host authority for the ice in the machines along the conveyor lines
## (Avery): a Belt Splitter shares what arrives between its belts; a Sorter
## sends each pit layer's ice down the belt picked for it; a Storage Silo
## holds ice while the line ahead is full and feeds it out steadily; an Ice
## Polisher turns blocks into polished ones worth more, and blocks of deep
## ice into CLEAR ice, the only ice sculptures can be carved from. Clear ice
## is kept back for the bear artist while one is at work. ConveyorService asks
## host_accepts() before a load sets out and hands it over with
## host_arrive(); loads leave through ConveyorService.host_ride(). Any
## machine's ice can also be taken by hand (request_take) or, from silos and
## polishers with no belt out, by a hauler bear (host_take).
## request_* -> _apply_* (host) -> _on_*_applied (every PC). World space.
## Saved as section "line_machines", reset by a new pit.
## Must NOT change money; packs only through InventoryService.host_*.

## Host: true while a bear artist wants clear ice kept back (set by WorkerArtist).
var artist_at_work: bool = false

var _conveyor: ConveyorService = null
# Host only.
var _stores: Dictionary[int, IceStore] = {}
var _wait: Dictionary[String, float] = {}  # line source -> seconds until its next load
var _sending: Dictionary[int, int] = {}  # the layer each machine sent last (it finishes that one first)
var _turn: Dictionary[int, int] = {}  # the belt each machine offers its next load first
var _polished: Dictionary[int, float] = {}  # seconds into each polisher's block


## The lines the machines stand on. Called by the level.
func setup(conveyor: ConveyorService) -> void:
	_conveyor = conveyor


## HOST ONLY: true if machine `key` can take a load of `form` when `coming`
## litres are already riding toward it.
func host_accepts(key: String, form: int, coming: float) -> bool:
	var m: Dictionary = by_key(key)
	if m.is_empty():
		return false
	var held: float = m["litres"]
	var most: float = config.pass_litres
	match m["kind"]:
		SILO:
			most = config.silo_litres
		POLISHER:
			if form != IceLoad.Form.BLOCK:
				return false
			held -= m["ready"] as float
			most = config.polisher_queue_litres
	return held + coming + IceLoad.unit(config, form) <= most + 0.01


## HOST ONLY: `batch` (an IceLoad) reached machine `key`. False if it is gone.
func host_arrive(key: String, batch: Dictionary) -> bool:
	assert(Net.is_host())
	var m: Dictionary = by_key(key)
	if m.is_empty():
		return false
	_apply_store(m["id"] as int, batch)
	return true


## Litres of ice a hauler may fetch from machine `id`: what waits in a silo or
## polisher whose belt goes nowhere (less the clear ice kept for the artist).
func waiting(id: int) -> float:
	var m: Dictionary = machine(id)
	if m.is_empty() or _conveyor.line_from("%s/0" % m["key"])["connected"]:
		return 0.0
	if m["kind"] == SILO:
		return m["litres"]
	return (m["ready"] as float) - _kept(m) if m["kind"] == POLISHER else 0.0


## HOST ONLY: a hauler takes up to `amount` of what waiting() offers. Returns
## the batch (IceLoad) it carries off.
func host_take(id: int, amount: float) -> Dictionary:
	assert(Net.is_host())
	return _apply_take(id, minf(amount, waiting(id)))


## HOST ONLY: the bear artist takes `amount` litres of clear ice from polisher
## `id`, or an empty batch if there isn't that much.
func host_take_clear(id: int, amount: float) -> Dictionary:
	assert(Net.is_host())
	return _apply_take_clear(id, amount)


## Asks to take machine `id`'s ice into the caller's pack (E on it).
func request_take(id: int) -> void:
	if Net.is_host():
		_apply_take_into_pack(Net.local_peer_id(), id)
	else:
		_rpc_take.rpc_id(Net.HOST_PEER_ID, id)


## The belt a sorter sends layer `layer` down: the one picked for it, or its
## first joined-up belt while that one goes nowhere. -1: none.
func route_of(m: Dictionary, layer: int) -> int:
	var routes: PackedInt32Array = m["routes"]
	var want: int = routes[layer] if layer < routes.size() else 0
	if _conveyor.line_from("%s/%d" % [m["key"], want])["connected"]:
		return want
	for out: int in outs(SORTER):
		if _conveyor.line_from("%s/%d" % [m["key"], out])["connected"]:
			return out
	return -1


func _process(delta: float) -> void:
	if not Net.is_host() or _conveyor == null:
		return
	for source: String in _wait:
		_wait[source] = maxf(_wait[source] - delta, 0.0)
	for m: Dictionary in machines:
		if (m["litres"] as float) <= 0.01 or not AutomationWork.works(m["pos"] as Vector3):
			continue
		if m["kind"] == POLISHER:
			_tick_polish(m, delta)
		_tick_send(m)


# Host: the block on the wheel gets a little shinier.
func _tick_polish(m: Dictionary, delta: float) -> void:
	var id: int = m["id"]
	var ready: float = m["ready"]
	if _store(id).litres(IceLoad.Form.BLOCK) <= 0.01 or ready + config.block_litres > config.polisher_stock_litres + 0.01:
		return
	_polished[id] = _polished.get(id, 0.0) + delta
	if _polished[id] >= config.polish_seconds:
		_polished[id] = 0.0
		_apply_polish(id)


# Host: offers the machine's ice to its belts, the one whose turn it is first.
func _tick_send(m: Dictionary) -> void:
	var id: int = m["id"]
	var count: int = outs(m["kind"] as String)
	var resting: bool = false
	for k: int in count:
		var out: int = (_turn.get(id, 0) + k) % count
		var line: Dictionary = _conveyor.line_from("%s/%d" % [m["key"], out])
		if not line["connected"]:
			continue
		if _wait.get(line["source"], 0.0) > 0.0:
			resting = true
			continue
		var at: int = _store(id).next_index(_sending.get(id, -1) as int, func(batch: Dictionary) -> bool: return _may_send(m, batch, out, line))
		if at >= 0:
			_turn[id] = (out + 1) % count
			_wait[line["source"]] = config.release_seconds
			_apply_send(id, at, line)
			return
	var stuck: bool = not resting and waiting(id) <= 0.01 and m["kind"] != POLISHER
	if stuck != m["stuck"]:
		_set_one(id, {"stuck": stuck})


# Host: may `batch` leave machine `m` on `line`, its belt number `out`?
func _may_send(m: Dictionary, batch: Dictionary, out: int, line: Dictionary) -> bool:
	var form: int = batch["form"]
	if m["kind"] == SORTER and route_of(m, batch["layer"] as int) != out:
		return false
	if m["kind"] == POLISHER:
		if form == IceLoad.Form.BLOCK:
			return false  # not polished yet
		if form == IceLoad.Form.CLEAR and (m["clear"] as float) - _kept(m) < config.block_litres - 0.01:
			return false  # the artist's
	return _conveyor.host_line_room(line, form)


# Litres of polisher `m`'s clear ice kept back for the artist.
func _kept(m: Dictionary) -> float:
	return minf(m["clear"] as float, config.artist_reserve_litres) if artist_at_work else 0.0


## Every PC, when a new pit is built: no machines.
func reset_for_new_pit() -> void:
	load_snapshot({})


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"machines": machines.duplicate(true), "next_id": _next_id, "stores": IceStore.save_all(_stores)}


## Restores get_snapshot() data ({}: none, as in older saves).
func load_snapshot(data: Dictionary) -> void:
	_wait.clear()
	_turn.clear()
	_sending.clear()
	_polished.clear()
	var saved: Dictionary = data.get("stores", {})
	IceStore.load_all(_stores, saved)
	var list: Array = data.get("machines", [])
	var next_id: int = data.get("next_id", 1)
	_on_machines_applied(list.duplicate(true), next_id)


## Lines for the debug overlay's "Line machines" panel.
func debug_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(["%d machines, clear ice kept for the artist: %s" % [machines.size(), artist_at_work]])
	for m: Dictionary in machines:
		out.append("  %s %s: %.0f L, %.0f polished (%.0f clear)%s" % [m["key"], TITLES[m["kind"]], m["litres"], m["ready"], m["clear"],
			", STUCK" if m["stuck"] else ""])
		for batch: Dictionary in _store(m["id"] as int).batches:
			out.append("    %.0f L %s, %s" % [batch["litres"], IceLoad.layer_name(batch["layer"] as int), IceLoad.FORM_NAMES[batch["form"]]])
	return out


@rpc("any_peer", "call_remote", "reliable")
func _rpc_take(id: int) -> void:
	if Net.is_host():
		_apply_take_into_pack(multiplayer.get_remote_sender_id(), id)


## HOST ONLY. Ice comes into machine `id`.
func _apply_store(id: int, batch: Dictionary) -> void:
	_store(id).add(batch)
	_send_totals(id)


## HOST ONLY. Batch number `at` of machine `id` sends one load down `line`.
func _apply_send(id: int, at: int, line: Dictionary) -> void:
	var store: IceStore = _store(id)
	var batch: Dictionary = store.take_from(at, IceLoad.unit(config, store.batches[at]["form"] as int))
	_sending[id] = batch["layer"]
	_send_totals(id)
	_conveyor.host_ride(line, batch)


## HOST ONLY. One block is polished: worth more, and clear if all of it is deep ice.
func _apply_polish(id: int) -> void:
	var store: IceStore = _store(id)
	var at: int = store.next_index(-1, func(batch: Dictionary) -> bool: return batch["form"] == IceLoad.Form.BLOCK)
	var block: Dictionary = store.take_from(at, config.block_litres)
	var deep: bool = (block["layer"] as int) >= config.clear_min_layer
	block["form"] = IceLoad.Form.CLEAR if deep else IceLoad.Form.POLISHED
	block["value"] = (block["value"] as float) * config.polish_value_multiplier
	store.add(block)
	_send_totals(id)


## HOST ONLY. Up to `amount` litres leave machine `id`, by hand or by bear.
## From a polisher only what is polished, and never the artist's clear ice.
func _apply_take(id: int, amount: float) -> Dictionary:
	var store: IceStore = _store(id)
	var m: Dictionary = machine(id)
	var taken: Dictionary
	if m.is_empty() or m["kind"] != POLISHER:
		taken = store.take(amount)
	else:
		var plain: IceStore = IceStore.new()
		var left: float = amount
		for form: int in [IceLoad.Form.POLISHED, IceLoad.Form.CLEAR]:
			var most: float = store.litres(form) - (_kept(m) if form == IceLoad.Form.CLEAR else 0.0)
			while left > 0.001 and most > 0.001:
				var at: int = store.next_index(-1, func(batch: Dictionary) -> bool: return batch["form"] == form)
				if at < 0:
					break
				var part: Dictionary = store.take_from(at, minf(left, most))
				left -= part["litres"] as float
				most -= part["litres"] as float
				plain.add(part)
		taken = plain.take(amount)
	_send_totals(id)
	return taken


## HOST ONLY. The artist's ice: `amount` litres of clear ice of one layer.
func _apply_take_clear(id: int, amount: float) -> Dictionary:
	var store: IceStore = _store(id)
	var at: int = store.next_index(-1, func(batch: Dictionary) -> bool:
		return batch["form"] == IceLoad.Form.CLEAR and (batch["litres"] as float) >= amount - 0.01)
	if at < 0:
		return {}
	var taken: Dictionary = store.take_from(at, amount)
	_send_totals(id)
	return taken


## HOST ONLY. Machine `id`'s ice goes into `peer_id`'s pack, as much as fits.
func _apply_take_into_pack(peer_id: int, id: int) -> void:
	var inventory: InventoryService = GameSession.inventory
	var room: float = inventory.get_capacity() - inventory.get_litres(peer_id)
	if room <= 0.01:
		Net.notify_peer(peer_id, "Your pack is full. Sell it to the polar bear first.")
		return
	var taken: Dictionary = _apply_take(id, room) if not machine(id).is_empty() else {}
	if taken.is_empty() or (taken["litres"] as float) <= 0.01:
		Net.notify_peer(peer_id, "No ice ready in here yet.")
		return
	inventory.host_add_ice(peer_id, taken["litres"] as float, taken["value"] as float, IceLoad.rate(taken))


func _store(id: int) -> IceStore:
	if not _stores.has(id):
		_stores[id] = IceStore.new()
	return _stores[id]


# Host: tells every PC how much ice machine `id` holds now.
func _send_totals(id: int) -> void:
	var store: IceStore = _store(id)
	var clear: float = store.litres(IceLoad.Form.CLEAR)
	_set_one(id, {"litres": store.litres(), "clear": clear, "ready": clear + store.litres(IceLoad.Form.POLISHED), "stuck": false})
