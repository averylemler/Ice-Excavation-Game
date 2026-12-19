class_name IceBlock
extends RefCounted
## One loose block of ice that a saw cut free: its own small grid of signed
## distances (IceBlockGrid, in pit space), what its ice is worth per litre,
## and its id. Can be cut further (the pieces become new blocks) and saved.
## Owned by IceBlockService. Pure data. Must NOT know about nodes or money.

var id: int = 0
var grid: IceBlockGrid = IceBlockGrid.new()
## Value litres per litre of ice (the layer it came from), before the
## sawn-block bonus.
var value_per_litre: float = 1.0
var litres: float = 0.0


## A block from IcePieces.copy_piece() data plus "value" (value litres) or
## "rate" (value per litre) and "shade".
static func from_piece(p_id: int, piece: Dictionary, cell_size: float) -> IceBlock:
	var block: IceBlock = IceBlock.new()
	block.id = p_id
	block.grid.cell_size = cell_size
	block.grid.padding_cells = 0
	block.grid.origin = piece["origin"]
	block.grid.points = piece["points"]
	block.grid.values = piece["values"]
	block.grid.block_size = Vector3(block.grid.points - Vector3i.ONE) * cell_size
	block.grid.shade = piece.get("shade", 0.0)
	block.litres = piece["litres"]
	if piece.has("rate"):
		block.value_per_litre = piece["rate"]
	else:
		block.value_per_litre = (piece.get("value", block.litres) as float) / maxf(block.litres, 0.0001)
	return block


## Pit-space box around the block's grid.
func bounds() -> AABB:
	return AABB(grid.origin, Vector3(grid.points - Vector3i.ONE) * grid.cell_size)


## True if pit-space point p is inside this block's ice.
func solid_at(p: Vector3) -> bool:
	return grid.sample(p) < 0.0


## Every separate piece of this block's ice (after a cut), as from_piece()
## data with this block's value rate. One piece = the block is still whole.
func pieces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for piece: PackedInt32Array in IcePieces.components(grid):
		var data: Dictionary = IcePieces.copy_piece(grid, piece)
		data["rate"] = value_per_litre
		data["shade"] = grid.shade
		out.append(data)
	return out


## Litres of ice left in the grid (after a chip or cut).
func measure() -> float:
	var total: float = 0.0
	for v: float in grid.values:
		total += clampf(0.5 - v / grid.cell_size, 0.0, 1.0)
	return total * grid.cell_size * grid.cell_size * grid.cell_size * IceVolume.LITRES_PER_CUBIC_METRE


## For save files and players joining.
func to_dict() -> Dictionary:
	return {"id": id, "o": grid.origin, "n": grid.points, "r": value_per_litre, "s": grid.shade,
			"l": litres, "v": grid.values.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)}


## Rebuilds a block from to_dict(). Null if the data is broken.
static func from_dict(data: Dictionary, cell_size: float) -> IceBlock:
	var points: Vector3i = data.get("n", Vector3i.ZERO)
	var count: int = points.x * points.y * points.z
	var bytes: PackedByteArray = data.get("v", PackedByteArray())
	if count <= 0 or bytes.is_empty():
		return null
	var raw: PackedByteArray = bytes.decompress(count * 4, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != count * 4:
		return null
	return from_piece(data.get("id", 0) as int, {"origin": data.get("o", Vector3.ZERO), "points": points,
			"values": raw.to_float32_array(), "litres": data.get("l", 0.0), "rate": data.get("r", 1.0),
			"shade": data.get("s", 0.0)}, cell_size)
