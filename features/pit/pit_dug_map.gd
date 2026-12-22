class_name PitDugMap
extends Node
## A top-down map of the ice that has been dug, for the ice shader (Avery:
## "I would still like to be able to see the ice I've dug"). The ice hides
## what's more than a few metres behind it (ice shader pass 4), and dug
## spaces under the ice are transparent ice too, which the shader can't see
## through. So for every column (dug_map_cells grid cells wide) this keeps
## the shallowest run of dug air below the original top of the ice (the
## flat surface, or a mound's top where a mound stands): B = 1 where a
## column has one, R and G = depth (m) below the flat surface of its top and
## bottom times B (so linear filtering in the shader gives soft edges).
## Inside a mound the depths are negative (BUGS B-026: a tunnel dug into a
## mound didn't show through the mound's ice). The shader
## marches into the ice along the view and shows dug space it meets, fading
## with the ice in between and with depth.
## Air made when the pit was made (find hollows and hidden caves, through
## PitTerrain.subtract_shape -> mark_initial) doesn't count: no spoilers.
## Neither does air outside the rim or under the ice.
## Columns are scanned a few at a time (dug_map_ms_per_frame): doing a whole new
## or loaded pit in one frame froze the game for about 0.4 s (BUGS B-052).
## Child of PitTerrain. Reads the volume; must NOT change it.

var _terrain: PitTerrain = null
var _cols: Vector2i = Vector2i.ZERO
var _cells: int = 4
var _data: PackedFloat32Array = PackedFloat32Array()
var _image: Image = null
var _texture: ImageTexture = null
## Sample points that were air when the pit was made: group (4x4x4 samples)
## -> one byte per sample.
var _initial: Dictionary[Vector3i, PackedByteArray] = {}
## Sample rows the scan may start above the flat surface (the tallest mound).
var _rows_above: int = 0
var _dirty_cols: Dictionary[Vector2i, bool] = {}
var _all_dirty: bool = false
## A whole pit being scanned: the chunk columns (chunk x, z) still to do.
var _chunk_cols: Array[Vector2i] = []
var _upload_wait: float = 0.0
var _uploads: int = 0
## Columns with a dug run, kept up to date by _scan(): counting all of them for
## the F3 overlay five times a second made it stutter (BUGS B-052).
var _dug: int = 0
var _last_ms: float = 0.0


## Follows `terrain`'s ice changes. Call after terrain.build().
func bind(terrain: PitTerrain) -> void:
	if _terrain == null:
		terrain.ice_changed.connect(_on_ice_changed)
	_terrain = terrain
	_cells = maxi(1, terrain.config.dug_map_cells)
	var v: PitVolume = terrain.volume
	_cols = Vector2i(ceili(float(v.points.x) / _cells), ceili(float(v.points.z) / _cells))
	var room: int = (v.points.y - 1 - _top_row(v)) / _cells
	_rows_above = mini(ceili(terrain.config.mound_height.y / (v.cell_size * _cells)) + 1, maxi(room, 0))
	_data = PackedFloat32Array()
	_data.resize(_cols.x * _cols.y * 3)
	_data.fill(0.0)
	_dug = 0
	_image = Image.create_from_data(_cols.x, _cols.y, false, Image.FORMAT_RGBF, _data.to_byte_array())
	_texture = ImageTexture.create_from_image(_image)
	_dirty_cols.clear()
	_chunk_cols.clear()
	_initial.clear()
	_all_dirty = false
	var mat: ShaderMaterial = terrain.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"dug_map", _texture)
		mat.set_shader_parameter(&"dug_map_on", true)
		mat.set_shader_parameter(&"dug_map_size", Vector2(_cols) * v.cell_size * _cells)


## Remembers which sample points in `area` (pit space) are air right now as
## made with the pit, not dug: PitTerrain.subtract_shape calls it for every
## find hollow and hidden cave.
func mark_initial(area: AABB) -> void:
	var v: PitVolume = _terrain.volume
	var step: float = v.cell_size * _cells
	var lo: Vector2i = Vector2i(floori(area.position.x / step), floori(area.position.z / step)).max(Vector2i.ZERO)
	var hi: Vector2i = Vector2i(floori(area.end.x / step), floori(area.end.z / step)).min(_cols - Vector2i.ONE)
	var top_row: int = _top_row(v)
	var r_lo: int = maxi(-_rows_above, floori((v.surface_y - area.end.y) / step))
	var r_hi: int = ceili((v.surface_y - area.position.y) / step)
	for cz: int in range(lo.y, hi.y + 1):
		for cx: int in range(lo.x, hi.x + 1):
			var x: int = _sample_x(v, cx)
			var z: int = _sample_x(v, cz, true)
			for r: int in range(r_lo, r_hi + 1):
				var y: int = top_row - r * _cells
				if y < 0:
					break
				if v.get_point(x, y, z) > 0.0:
					var g: Vector3i = Vector3i(cx >> 2, (r + _rows_above) >> 2, cz >> 2)
					if not _initial.has(g):
						var bytes: PackedByteArray = PackedByteArray()
						bytes.resize(64)
						_initial[g] = bytes
					_initial[g][(cx & 3) + 4 * (((r + _rows_above) & 3) + 4 * (cz & 3))] = 1
	_all_dirty = true


## Depth below the flat surface of the top and bottom of the shallowest dug
## run in the column at pit-space (x, z) (negative inside a mound):
## Vector2(-1, -1) if nothing is dug there. For tests.
func column_at(x: float, z: float) -> Vector2:
	var c: Vector2i = Vector2i(floori(x / (_terrain.volume.cell_size * _cells)), floori(z / (_terrain.volume.cell_size * _cells)))
	if c.x < 0 or c.y < 0 or c.x >= _cols.x or c.y >= _cols.y:
		return Vector2(-1.0, -1.0)
	var i: int = (c.x + c.y * _cols.x) * 3
	return Vector2(_data[i], _data[i + 1]) if _data[i + 2] > 0.0 else Vector2(-1.0, -1.0)


## Recomputes every column now and uploads the map (tests, tools).
func rebuild_now() -> void:
	_all_dirty = true
	_scan_some(INF)
	_upload()


## Number of columns with a dug run.
func dug_columns() -> int:
	return _dug


## Lines for the debug overlay's ice panel.
func debug_lines() -> PackedStringArray:
	var dug: int = dug_columns()
	return PackedStringArray(["dug map %dx%d columns, %d dug, %d uploads, last step %.1f ms" % [
			_cols.x, _cols.y, dug, _uploads, _last_ms]])


func _process(delta: float) -> void:
	_upload_wait -= delta
	if _upload_wait > 0.0 or (_dirty_cols.is_empty() and _chunk_cols.is_empty() and not _all_dirty):
		return
	var t0: int = Time.get_ticks_usec()
	if _scan_some(_terrain.config.dug_map_ms_per_frame):
		_upload_wait = 1.0 / maxf(_terrain.config.dug_map_updates_per_second, 0.1)
		_upload()
	_last_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _on_ice_changed(area: AABB) -> void:
	if _terrain == null:
		return
	var v: PitVolume = _terrain.volume
	if area.size.x >= v.points.x * v.cell_size * 0.9:
		_all_dirty = true  # a new or loaded pit
		return
	var step: float = v.cell_size * _cells
	var lo: Vector2i = Vector2i(floori(area.position.x / step) - 1, floori(area.position.z / step) - 1).max(Vector2i.ZERO)
	var hi: Vector2i = Vector2i(floori(area.end.x / step) + 1, floori(area.end.z / step) + 1).min(_cols - Vector2i.ONE)
	for cz: int in range(lo.y, hi.y + 1):
		for cx: int in range(lo.x, hi.x + 1):
			_dirty_cols[Vector2i(cx, cz)] = true


# Scans columns that changed for about `budget_ms`. True once all are done.
func _scan_some(budget_ms: float) -> bool:
	var t0: int = Time.get_ticks_usec()
	if _all_dirty:
		_all_dirty = false
		_data.fill(0.0)
		_dug = 0
		_dirty_cols.clear()
		_chunk_cols = _changed_chunk_columns()
	var per: int = maxi(1, _terrain.volume.chunk_cells / _cells)
	while not _chunk_cols.is_empty():
		var chunk: Vector2i = _chunk_cols.pop_back()
		for dz: int in per:
			for dx: int in per:
				var col: Vector2i = chunk * per + Vector2i(dx, dz)
				if col.x < _cols.x and col.y < _cols.y:
					_scan(col)
		if (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			return _chunk_cols.is_empty() and _dirty_cols.is_empty()
	for col: Vector2i in _dirty_cols.keys():
		_scan(col)
		_dirty_cols.erase(col)
		if (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms:
			break
	return _dirty_cols.is_empty()


# Sends the map to the ice shader.
func _upload() -> void:
	_image.set_data(_cols.x, _cols.y, false, Image.FORMAT_RGBF, _data.to_byte_array())
	_texture.update(_image)
	_uploads += 1


# Every chunk column (chunk x, z) with a changed chunk in it.
func _changed_chunk_columns() -> Array[Vector2i]:
	var seen: Dictionary[Vector2i, bool] = {}
	for key: Vector3i in _terrain.volume.changed_chunks():
		seen[Vector2i(key.x, key.z)] = true
	return seen.keys()


# Finds the shallowest run of dug air in one column, scanning down from the
# original top of the ice (a mound's top, else the flat surface) one map step
# (sample row) at a time, skipping chunks nobody changed.
func _scan(col: Vector2i) -> void:
	var v: PitVolume = _terrain.volume
	var x: int = _sample_x(v, col.x)
	var z: int = _sample_x(v, col.y, true)
	var top_row: int = _top_row(v)
	var mound_h: float = _mound_height(v, x, z)
	var top: float = 0.0
	var bottom: float = 0.0
	var found: bool = false
	var r: int = -mini(ceili(mound_h / (v.cell_size * _cells)), _rows_above)
	var floor_row: int = v.floor_row()
	while top_row - r * _cells > floor_row:
		var y: int = top_row - r * _cells
		var key: Vector3i = Vector3i(x / v.chunk_cells, y / v.chunk_cells, z / v.chunk_cells)
		if not v.is_changed(key):
			if found:
				break  # untouched ice ends the run
			# Skip the rest of the chunk: the next sample row below it.
			r = maxi(r + 1, ceili(float(top_row - key.y * v.chunk_cells + 1) / _cells))
			continue
		if _is_dug(v, x, y, z, col, r, mound_h):
			var depth: float = v.surface_y - y * v.cell_size
			if not found:
				top = depth
				found = true
			bottom = depth
		elif found:
			break
		r += 1
	var i: int = (col.x + col.y * _cols.x) * 3
	_dug += int(found) - int(_data[i + 2] > 0.0)
	_data[i] = top if found else 0.0
	_data[i + 1] = bottom + v.cell_size * _cells * 0.5 if found else 0.0
	_data[i + 2] = 1.0 if found else 0.0


# Air now, ice originally (the flat ice, or a mound of mound_h m above it),
# and not air from when the pit was made.
func _is_dug(v: PitVolume, x: int, y: int, z: int, col: Vector2i, r: int, mound_h: float) -> bool:
	if v.get_point(x, y, z) <= 0.0:
		return false
	if v.rules.original(x, y, z) > 0.0 and y * v.cell_size >= v.surface_y + mound_h:
		return false
	var row: int = r + _rows_above
	var bytes: PackedByteArray = _initial.get(Vector3i(col.x >> 2, row >> 2, col.y >> 2), PackedByteArray())
	return bytes.is_empty() or bytes[(col.x & 3) + 4 * ((row & 3) + 4 * (col.y & 3))] == 0


# Height (m) of the mound standing on grid column (x, z), 0 if none.
func _mound_height(v: PitVolume, x: int, z: int) -> float:
	var h: float = 0.0
	for mound: AABB in v.rules.mounds:
		h = maxf(h, PitMounds.height_at(x * v.cell_size, z * v.cell_size, mound))
	return h


# Grid row of the first sample row (the original surface).
func _top_row(v: PitVolume) -> int:
	return floori(v.surface_y / v.cell_size)


# Grid x (or z) of a map column's samples.
func _sample_x(v: PitVolume, c: int, along_z: bool = false) -> int:
	return mini(c * _cells + _cells / 2, (v.points.z if along_z else v.points.x) - 1)
