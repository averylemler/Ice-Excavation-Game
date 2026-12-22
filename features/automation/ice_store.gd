class_name IceStore
extends RefCounted
## The ice inside one machine, kept apart by form and layer (IceLoad), so a
## Sorter can send deep ice its own way and an Ice Polisher knows which blocks
## turn clear. Host only: services own these and tell the other PCs the totals.
## Must NOT touch money, packs or nodes.

var batches: Array[Dictionary] = []


## Litres held, of one IceLoad.Form or (-1) of all.
func litres(form: int = -1) -> float:
	var total: float = 0.0
	for batch: Dictionary in batches:
		if form < 0 or batch["form"] == form:
			total += batch["litres"]
	return total


## Puts `batch` in, together with any of the same form and layer.
func add(batch: Dictionary) -> void:
	if (batch["litres"] as float) <= 0.0:
		return
	for mine: Dictionary in batches:
		if mine["form"] == batch["form"] and mine["layer"] == batch["layer"]:
			for key: String in ["litres", "value", "raw"]:
				mine[key] = (mine[key] as float) + (batch[key] as float)
			return
	batches.append(batch.duplicate())


## Takes up to `amount` litres out of batch number `index`.
func take_from(index: int, amount: float) -> Dictionary:
	var mine: Dictionary = batches[index]
	var have: float = mine["litres"]
	var part: Dictionary = mine.duplicate()
	if amount >= have - 0.001:
		batches.remove_at(index)
		return part
	for key: String in ["litres", "value", "raw"]:
		part[key] = (mine[key] as float) * amount / have
		mine[key] = (mine[key] as float) - (part[key] as float)
	return part


## Takes up to `amount` litres of any mix (batches of IceLoad.Form `skip`
## stay), oldest batch first. Returns one batch with the parts added up.
func take(amount: float, skip: int = -1) -> Dictionary:
	var out: Dictionary = IceLoad.make(IceLoad.Form.LOOSE, 0, 0.0, 0.0, 0.0)
	var i: int = 0
	while i < batches.size() and (out["litres"] as float) < amount - 0.001:
		if batches[i]["form"] == skip:
			i += 1
			continue
		var before: int = batches.size()
		var part: Dictionary = take_from(i, amount - (out["litres"] as float))
		for key: String in ["litres", "value", "raw"]:
			out[key] = (out[key] as float) + (part[key] as float)
		if batches.size() == before:
			break  # that batch had enough
	return out


## The batch to send next: of layer `prefer` if there is one (a machine
## finishes one kind before it starts another, so blocks stay pure), else the
## biggest. `allowed` (batch -> bool) says which may go. -1: none.
func next_index(prefer: int, allowed: Callable = Callable()) -> int:
	var best: int = -1
	for i: int in batches.size():
		if allowed.is_valid() and not allowed.call(batches[i]):
			continue
		if batches[i]["layer"] == prefer:
			return i
		if best < 0 or (batches[i]["litres"] as float) > (batches[best]["litres"] as float):
			best = i
	return best


## A store holding `saved` (the `batches` of another one).
static func from_batches(saved: Array) -> IceStore:
	var store: IceStore = IceStore.new()
	for batch: Dictionary in saved:
		store.batches.append(batch.duplicate())
	return store


## Stores by machine id as save data, and back.
static func save_all(stores: Dictionary[int, IceStore]) -> Dictionary:
	var out: Dictionary = {}
	for id: int in stores:
		out[id] = stores[id].batches.duplicate(true)
	return out


## Reads save_all() data into `stores`.
static func load_all(stores: Dictionary[int, IceStore], saved: Dictionary) -> void:
	stores.clear()
	for id: int in saved:
		var list: Array = saved[id]
		stores[id] = from_batches(list)
