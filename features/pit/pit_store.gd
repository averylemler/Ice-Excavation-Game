class_name PitStore
extends RefCounted
## The storage half of PitVolume (split to keep scripts short, like PitMeshes):
## a big signed-distance grid (like IceVolume) that is stored SPARSELY. Only
## chunks that were changed keep their numbers; every other chunk is computed
## from the flat original surface on demand, and chunks that were dug out
## completely shrink to an "all air" marker. So memory grows with the surface
## you dug, not with the size of the pit.
## Ice only fills the inside of the rim (PitOutline), which widens as it goes
## down; outside it is air, and so are the floor_gap_cells rows under the ice.
## Grid point (0,0,0) is at pit-space (0,0,0). Deterministic on every PC.
## Must NOT cut ice (PitVolume does) or know about meshes, nodes or players.

const CLAMP_CELLS: float = 3.0

var cell_size: float = 0.06
var chunk_cells: int = 16
var points: Vector3i = Vector3i.ZERO
var chunk_count: Vector3i = Vector3i.ZERO
var surface_y: float = 0.0
## Layers, hardness and value of every spot.
var rules: PitRules = PitRules.new()

var _config: PitConfig = null
var _limit: float = 0.0
## Changed chunks: chunk coord -> its points (chunk_cells^3). Empty = all air.
var _chunks: Dictionary[Vector3i, PackedFloat32Array] = {}


## Sets up an untouched pit from the config.
func setup(config: PitConfig) -> void:
	_config = config
	cell_size = config.cell_size
	chunk_cells = config.chunk_cells
	surface_y = config.depth()
	_limit = CLAMP_CELLS * cell_size
	points = Vector3i(ceili(config.size_xz.x / cell_size) + 1,
			ceili(surface_y / cell_size) + 1 + config.air_cells_above,
			ceili(config.size_xz.y / cell_size) + 1)
	chunk_count = Vector3i((Vector3(points) / chunk_cells).ceil())
	rules.setup(config, points, _limit)
	_chunks.clear()


## Surface-row chunks the rim crosses: meshed for real when a pit is made,
## because the flat sheet (PitSurface) can't draw the rim's edge.
func rim_chunks() -> Array[Vector3i]:
	var row: int = floori(surface_y / cell_size) / chunk_cells
	var out: Array[Vector3i] = []
	for cz: int in chunk_count.z:
		for cx: int in chunk_count.x:
			if chunk_state(Vector3i(cx, row, cz)) == PitOutline.EDGE:
				out.append(Vector3i(cx, row, cz))
	return out


## PitOutline.INSIDE / EDGE / OUTSIDE for one chunk.
func chunk_state(key: Vector3i) -> int:
	return chunk_states()[key.x + chunk_count.x * (key.y + chunk_count.y * key.z)]


## INSIDE / EDGE / OUTSIDE for every chunk (cx + count.x * (cy + count.y * cz)).
## Shared, read-only.
func chunk_states() -> PackedByteArray:
	return PitOutline.chunk_states(_config, points, cell_size, _limit, chunk_cells)


## Grid row of the ice's underside (the floor gap is below it).
func floor_row() -> int:
	return _config.floor_gap_cells


## Every changed chunk.
func changed_chunks() -> Array[Vector3i]:
	return _chunks.keys()


## True if the chunk at `key` was changed (dug, filled or hollowed).
func is_changed(key: Vector3i) -> bool:
	return _chunks.has(key)


## Pit-space position of a grid point.
func point_position(p: Vector3i) -> Vector3:
	return Vector3(p) * cell_size


## Grid value at a point (air above the grid, rock-hard ice outside it).
func get_point(x: int, y: int, z: int) -> float:
	if y >= points.y:
		return _limit
	if x < 0 or y < 0 or z < 0 or x >= points.x or z >= points.z:
		return -_limit
	var key: Vector3i = Vector3i(x / chunk_cells, y / chunk_cells, z / chunk_cells)
	var data: PackedFloat32Array = _chunks.get(key, PackedFloat32Array())
	if not _chunks.has(key):
		return _original(x, y, z)
	if data.is_empty():
		return _limit
	var l: Vector3i = Vector3i(x, y, z) - key * chunk_cells
	return data[l.x + chunk_cells * (l.y + chunk_cells * l.z)]


## Smoothly interpolated value at a pit-space position.
func sample(p: Vector3) -> float:
	var g: Vector3 = p / cell_size
	var i: Vector3i = Vector3i(g.floor())
	var f: Vector3 = g - Vector3(i)
	var c00: float = lerpf(get_point(i.x, i.y, i.z), get_point(i.x + 1, i.y, i.z), f.x)
	var c10: float = lerpf(get_point(i.x, i.y + 1, i.z), get_point(i.x + 1, i.y + 1, i.z), f.x)
	var c01: float = lerpf(get_point(i.x, i.y, i.z + 1), get_point(i.x + 1, i.y, i.z + 1), f.x)
	var c11: float = lerpf(get_point(i.x, i.y + 1, i.z + 1), get_point(i.x + 1, i.y + 1, i.z + 1), f.x)
	return lerpf(lerpf(c00, c10, f.y), lerpf(c01, c11, f.y), f.z)


## Values are clamped to +-this (metres): air or solid ice beyond it.
func clamp_limit() -> float:
	return _limit


## Every changed chunk's points (empty = all air). Shared, do not modify:
## used by PitVolumeCodec for save files.
func chunk_data() -> Dictionary[Vector3i, PackedFloat32Array]:
	return _chunks


## Replaces all changed chunks (PitVolumeCodec, loading a save).
func set_chunk_data(data: Dictionary[Vector3i, PackedFloat32Array]) -> void:
	_chunks = data


## Rough memory used by changed chunks, in MB (debug overlay).
func memory_mb() -> float:
	var full: int = 0
	for values: PackedFloat32Array in _chunks.values():
		full += 1 if not values.is_empty() else 0
	return full * chunk_cells * chunk_cells * chunk_cells * 4.0 / 1048576.0


# The untouched value at a grid point: ice from the floor gap up to the
# surface, inside the rim.
func _original(x: int, y: int, z: int) -> float:
	return rules.original(x, y, z)


# The stored points of a chunk, creating them from the original surface (or
# all air) the first time the chunk changes.
func _materialize(key: Vector3i) -> PackedFloat32Array:
	if _chunks.has(key) and not _chunks[key].is_empty():
		return _chunks[key]
	var c: int = chunk_cells
	var data: PackedFloat32Array = PackedFloat32Array()
	data.resize(c * c * c)
	if _chunks.has(key):
		data.fill(_limit)  # was all air
	else:
		var o: Vector3i = key * c
		var state: int = chunk_state(key)
		for ly: int in c:
			var y: int = mini(o.y + ly, points.y - 1)
			var flat: float = rules.row_base[y]
			for lz: int in c:
				var row: int = c * (ly + c * lz)
				if state != PitOutline.EDGE:
					for lx: int in c:
						data[row + lx] = flat if state == PitOutline.INSIDE else _limit
					continue
				var z: int = mini(o.z + lz, points.z - 1)
				for lx: int in c:
					data[row + lx] = maxf(flat, rules.outline_at(mini(o.x + lx, points.x - 1), y, z))
	return data
