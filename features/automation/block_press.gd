class_name BlockPress
extends RefCounted
## What is inside every Block Compactor (host only, owned by
## ConveyorService): the ice waiting to become the next block, and the blocks
## waiting to ride on or be fetched. A block counts as the shallowest layer
## any of its ice came from, so only pure deep ice can later turn clear.
## Must NOT touch money, packs or nodes.

var _fill: Dictionary[int, Dictionary] = {}  # id -> IceLoad batch
var _stock: Dictionary[int, IceStore] = {}


## Puts loose `batch` into compactor `id` and presses every full block, each
## worth `multiplier` times its ice. Returns the new blocks' value litres.
func press(id: int, batch: Dictionary, block_litres: float, multiplier: float) -> PackedFloat32Array:
	var made: PackedFloat32Array = PackedFloat32Array()
	var fill: Dictionary = _fill.get(id, {})
	if fill.is_empty():
		fill = batch.duplicate()
	else:
		fill["layer"] = mini(fill["layer"] as int, batch["layer"] as int)
		fill["litres"] = (fill["litres"] as float) + (batch["litres"] as float)
		fill["raw"] = (fill["raw"] as float) + (batch["raw"] as float)
	while (fill["litres"] as float) >= block_litres - 0.001:
		var litres: float = fill["litres"]
		var raw: float = (fill["raw"] as float) * block_litres / litres
		stock(id).add(IceLoad.make(IceLoad.Form.BLOCK, fill["layer"] as int, block_litres, raw * multiplier, raw))
		made.append(raw * multiplier)
		fill["litres"] = maxf(litres - block_litres, 0.0)
		fill["raw"] = maxf((fill["raw"] as float) - raw, 0.0)
		fill["layer"] = batch["layer"]  # what is left over came with this load
	if (fill["litres"] as float) <= 0.001:
		_fill.erase(id)
	else:
		_fill[id] = fill
	return made


## Litres toward compactor `id`'s next block.
func fill_litres(id: int) -> float:
	return _fill[id]["litres"] if _fill.has(id) else 0.0


## The blocks waiting in compactor `id`.
func stock(id: int) -> IceStore:
	if not _stock.has(id):
		_stock[id] = IceStore.new()
	return _stock[id]


## Save data.
func to_dict() -> Dictionary:
	return {"fill": _fill.duplicate(true), "stock": IceStore.save_all(_stock)}


## Restores to_dict() data.
func from_dict(data: Dictionary) -> void:
	var fill: Dictionary = data.get("fill", {})
	_fill.assign(fill.duplicate(true))
	var saved: Dictionary = data.get("stock", {})
	IceStore.load_all(_stock, saved)


## Reads an older save's compactors (their litres, and the values kept beside
## them), whose blocks were pressed at `multiplier`.
func from_older_save(compactors: Array, fill_values: Dictionary, stock_values: Dictionary, multiplier: float) -> void:
	from_dict({})
	for c: Dictionary in compactors:
		var id: int = c["id"]
		var litres: float = c["litres"]
		if litres > 0.001:
			_fill[id] = IceLoad.loose(litres, fill_values.get(id, litres) as float)
		var blocks: float = c["stock"]
		if blocks > 0.001:
			var value: float = stock_values.get(id, blocks)
			var raw: float = value / maxf(multiplier, 0.01)
			stock(id).add(IceLoad.make(IceLoad.Form.BLOCK, IceLoad.layer_of(raw / blocks), blocks, value, raw))
