class_name BlueprintService
extends Node
## Host authority for blueprints (Avery): you pay to place a glowing outline
## of anything you can build, then fill it with ice from your pack (E) until it
## is built; it stays where it is, saved, until it is built or cancelled (X:
## the money and the ice come back). Machines cost first_price for the first
## of a kind and price_step more for each one after; runs (belts) cost per
## metre. What each kind is comes from BlueprintKind (registered by the
## system that owns it). Blueprints are world space: {"id": int, "kind":
## StringName, "a": Vector3, "b": Vector3 (its other end: a run, a rope, a bridge; = a if it has none), "yaw":
## float, "need": float, "have": float (litres), "paid": int}.
## request_* -> _apply_* (host) -> _on_blueprints_applied (every PC).
## Saved as section "blueprints", reset by a new pit.
## Must NOT change money or packs except through EconomyService and InventoryService.

## Two blueprints can't stand closer than this (m): a second click would only
## put one inside the other.
const SAME_SPOT: float = 0.3

## Every PC: a blueprint was placed, filled, built or cancelled.
signal blueprints_changed()
## Every PC: blueprint `id` became the real thing (of kind `kind`) at `at`.
signal built(kind: StringName, at: Vector3)


var blueprints: Array[Dictionary] = []

var _kinds: Dictionary[StringName, BlueprintKind] = {}
var _next_id: int = 1
# Host only: value of the ice put into each blueprint (given back on cancel).
var _values: Dictionary[int, float] = {}


## Adds a kind of blueprint (every PC, before any are placed).
func register_kind(kind: BlueprintKind) -> void:
	_kinds[kind.id] = kind


## The kind `id`, or null.
func kind(id: StringName) -> BlueprintKind:
	return _kinds.get(id) as BlueprintKind


## Index in `blueprints` of blueprint `id`, or -1.
func index_of(id: int) -> int:
	for i: int in blueprints.size():
		if blueprints[i]["id"] == id:
			return i
	return -1


## How many of `kind_id` there are: built ones and blueprints.
func count_of(kind_id: StringName) -> int:
	var k: BlueprintKind = kind(kind_id)
	var n: int = k.built_count.call() if k != null else 0
	for bp: Dictionary in blueprints:
		if bp["kind"] == kind_id:
			n += 1
	return n


## What placing the next `kind_id` from a to b costs (dollars). Every PC.
func price_of(kind_id: StringName, a: Vector3 = Vector3.ZERO, b: Vector3 = Vector3.ZERO) -> int:
	var k: BlueprintKind = kind(kind_id)
	if k == null:
		return 0
	if k.is_run:
		return ceili(BlueprintRuns.flat(a, b) * k.price_per_metre - 0.001)
	return k.first_price + k.price_step * count_of(kind_id)


## Litres of ice that build `kind_id` from a to b.
func litres_of(kind_id: StringName, a: Vector3 = Vector3.ZERO, b: Vector3 = Vector3.ZERO) -> float:
	var k: BlueprintKind = kind(kind_id)
	if k == null:
		return 0.0
	return k.litres * BlueprintRuns.flat(a, b) if k.is_run else k.litres


## Why `kind_id` can't be placed from a to b right now, or "" (every PC;
## money is checked by the host).
func refusal(kind_id: StringName, a: Vector3, b: Vector3) -> String:
	var why: String = kind_refusal(kind_id)
	if why != "":
		return why
	if not kind(kind_id).is_run:
		for bp: Dictionary in blueprints:
			if (bp["a"] as Vector3).distance_to(a) < SAME_SPOT and not _kind_of(bp).is_run:
				return "There is a blueprint here already. Press E on it to fill it with ice."
	var because: String = kind(kind_id).refusal.call(a, b)
	return because


## What the next `kind_id` costs, for hints and build menu cards:
## "$500 + 404 lbs of ice" (belts: per metre).
func cost_text(kind_id: StringName) -> String:
	var k: BlueprintKind = kind(kind_id)
	if k == null:
		return ""
	var ice: String = "%s of ice" % IceWeight.text(k.litres)
	if k.is_run:
		return "%s + %s per metre" % [Format.money(int(k.price_per_metre)), ice]
	var price: int = price_of(kind_id)
	return ice if price <= 0 else "%s + %s" % [Format.money(price), ice]


## Why no `kind_id` can be placed anywhere right now (not bought, or all
## built), or "". Every PC.
func kind_refusal(kind_id: StringName) -> String:
	var k: BlueprintKind = kind(kind_id)
	if k == null:
		return "Nothing to build."
	if not k.unlocked.call():
		return k.locked_text
	var most: int = k.most()
	if count_of(kind_id) >= most:
		return "%s: you have all %d you can build. Take one down first." % [k.title, most]
	return ""


## Asks to place a blueprint of `kind_id` from a to b (machines: at a), facing `yaw`.
func request_place(kind_id: StringName, a: Vector3, b: Vector3, yaw: float) -> void:
	if Net.is_host():
		_apply_place(Net.local_peer_id(), kind_id, a, b, yaw)
	else:
		_rpc_place.rpc_id(Net.HOST_PEER_ID, kind_id, a, b, yaw)


## Asks to pour ice from the caller's pack into blueprint `id` (E on it).
func request_fill(id: int) -> void:
	if Net.is_host():
		_apply_fill(Net.local_peer_id(), id)
	else:
		_rpc_fill.rpc_id(Net.HOST_PEER_ID, id)


## Asks to cancel blueprint `id` (X on it): its money and ice come back.
func request_cancel(id: int) -> void:
	if Net.is_host():
		_apply_cancel(Net.local_peer_id(), id)
	else:
		_rpc_cancel.rpc_id(Net.HOST_PEER_ID, id)


## HOST ONLY (cheat): builds every blueprint now, free of ice.
func host_finish_all() -> int:
	assert(Net.is_host())
	var list: Array[Dictionary] = blueprints.duplicate(true)
	_values.clear()
	_set_blueprints([] as Array[Dictionary])
	for bp: Dictionary in list:
		_build(bp)
	return list.size()


## Every PC, when a new pit is built: no blueprints.
func reset_for_new_pit() -> void:
	load_snapshot({})


## Save / late-join data.
func get_snapshot() -> Dictionary:
	return {"blueprints": blueprints.duplicate(true), "next_id": _next_id, "values": _values.duplicate()}


## Restores get_snapshot() data.
func load_snapshot(data: Dictionary) -> void:
	var values: Dictionary = data.get("values", {})
	_values.assign(values)
	var list: Array = data.get("blueprints", [])
	var next_id: int = data.get("next_id", 1)
	_on_blueprints_applied(list, next_id)


## Lines for the debug overlay's "Blueprints" panel.
func debug_lines() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(["%d blueprints" % blueprints.size()])
	for id: StringName in _kinds:
		out.append("  %s: %d (built + blueprints), next costs $%d" % [id, count_of(id), price_of(id)])
	for bp: Dictionary in blueprints:
		out.append("  #%d %s: %.0f / %.0f L, paid $%d" % [bp["id"], bp["kind"], bp["have"], bp["need"], bp["paid"]])
	return out


@rpc("any_peer", "call_remote", "reliable")
func _rpc_place(kind_id: StringName, a: Vector3, b: Vector3, yaw: float) -> void:
	if Net.is_host():
		_apply_place(multiplayer.get_remote_sender_id(), kind_id, a, b, yaw)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_fill(id: int) -> void:
	if Net.is_host():
		_apply_fill(multiplayer.get_remote_sender_id(), id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_cancel(id: int) -> void:
	if Net.is_host():
		_apply_cancel(multiplayer.get_remote_sender_id(), id)


## HOST ONLY. Pays for and places a blueprint.
func _apply_place(peer_id: int, kind_id: StringName, a: Vector3, b: Vector3, yaw: float) -> void:
	var why: String = refusal(kind_id, a, b)
	if why != "":
		Net.notify_peer(peer_id, why)
		return
	var price: int = price_of(kind_id, a, b)
	if price > 0 and not GameSession.economy.host_try_spend(price, &"blueprint"):
		Net.notify_peer(peer_id, "Placing this %s costs %s. You don't have enough money yet." % [
			kind(kind_id).title, Format.money(price)])
		return
	var list: Array[Dictionary] = blueprints.duplicate(true)
	var bp: Dictionary = {"id": _next_id, "kind": kind_id, "a": a, "b": b,
		"yaw": yaw, "need": litres_of(kind_id, a, b), "have": 0.0, "paid": price}
	list.append(bp)
	_next_id += 1
	_set_blueprints(list)
	Net.notify_peer(peer_id, "%s blueprint placed%s. Press E on it to fill it with ice from your pack." % [
		kind(kind_id).title, " (%s)" % Format.money(price) if price > 0 else ""])


## HOST ONLY. Pours `peer_id`'s pack into blueprint `id`; for a belt, what
## is left runs on into the belt blueprints joined to it. Full blueprints
## are built.
func _apply_fill(peer_id: int, id: int) -> void:
	var inventory: InventoryService = GameSession.inventory
	if inventory.get_litres(peer_id) <= 0.01:
		Net.notify_peer(peer_id, "Your pack is empty. Dig some ice, then press E on the blueprint to build it.")
		return
	var list: Array[Dictionary] = blueprints.duplicate(true)
	var done: Array[Dictionary] = []
	var start: int = index_of(id)
	var run: bool = start >= 0 and _kind_of(blueprints[start]).is_run
	for index: int in BlueprintRuns.fill_order(blueprints, start, run):
		var bp: Dictionary = list[index]
		var have: float = inventory.get_litres(peer_id)
		var pour: float = minf(have, (bp["need"] as float) - (bp["have"] as float))
		if pour <= 0.0:
			break
		var before: float = inventory.get_value(peer_id)
		inventory.host_remove_ice(peer_id, pour)
		_values[bp["id"]] = _values.get(bp["id"], 0.0) + before - inventory.get_value(peer_id)
		bp["have"] = (bp["have"] as float) + pour
		if (bp["have"] as float) >= (bp["need"] as float) - 0.01:
			done.append(bp)
	for bp: Dictionary in done:
		list.erase(bp)
		_values.erase(bp["id"])
	_set_blueprints(list)
	for bp: Dictionary in done:
		_build(bp)
	if not done.is_empty():
		Net.notify_peer(peer_id, "%s built!" % _kind_of(done[0]).title)


## HOST ONLY. Gives back the blueprint's money and as much of its ice as fits in the pack.
func _apply_cancel(peer_id: int, id: int) -> void:
	var index: int = index_of(id)
	if index < 0:
		return
	var bp: Dictionary = blueprints[index]
	var paid: int = bp["paid"]
	var have: float = bp["have"]
	if paid > 0:
		GameSession.economy.host_add_money(paid, &"blueprint_refund")
	if have > 0.01:
		var value: float = _values.get(id, have)
		GameSession.inventory.host_add_ice(peer_id, have, value)
	_values.erase(id)
	var list: Array[Dictionary] = blueprints.duplicate(true)
	list.remove_at(index)
	_set_blueprints(list)
	Net.notify_peer(peer_id, "%s blueprint cancelled%s." % [_kind_of(bp).title,
		": %s back" % Format.money(paid) if paid > 0 else ""])


# HOST ONLY. A full blueprint becomes the real thing.
func _build(bp: Dictionary) -> void:
	var kind_id: StringName = bp["kind"]
	var a: Vector3 = bp["a"]
	var b: Vector3 = bp["b"]
	var yaw: float = bp["yaw"]
	kind(kind_id).build.call(a, b, yaw)
	_on_built_remote.rpc(kind_id, a)
	built.emit(kind_id, a)


func _kind_of(bp: Dictionary) -> BlueprintKind:
	var kind_id: StringName = bp["kind"]
	return kind(kind_id)


func _set_blueprints(list: Array[Dictionary]) -> void:
	_on_blueprints_applied(list, _next_id)
	_on_blueprints_applied_remote.rpc(list, _next_id)


@rpc("authority", "call_remote", "reliable")
func _on_blueprints_applied_remote(list: Array, next_id: int) -> void:
	_on_blueprints_applied(list, next_id)


@rpc("authority", "call_remote", "reliable")
func _on_built_remote(kind_id: StringName, at: Vector3) -> void:
	built.emit(kind_id, at)


## Every PC.
func _on_blueprints_applied(list: Array, next_id: int) -> void:
	blueprints.assign(list)
	_next_id = maxi(next_id, 1)
	blueprints_changed.emit()
