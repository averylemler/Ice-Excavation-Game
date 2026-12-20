class_name PitAirPass
extends RefCounted
## One pass of PitAirMap on a worker thread: reads air flags for the chunks
## that changed, then joins touching air blocks of every node chunk into
## pockets (union-find) and finds which pockets reach the open air.
## Works only on its own snapshot and the flags dictionary PitAirMap hands
## over (PitAirMap doesn't touch it while the pass runs). Must NOT touch nodes.

var _v: PitVolume
var _nodes: Dictionary[Vector3i, bool]
var _redo: Array[Vector3i]
var _flags: Dictionary[Vector3i, PackedByteArray]
var _block: int
var _per: int
var _open_type: Dictionary[Vector3i, bool]
var _parent: PackedInt32Array = PackedInt32Array()


## `nodes` = chunks to label (every changed chunk among them), `redo` = the
## ones whose flags must be re-read from `snap`, `flags` = cached flags
## (updated in place), `block` = cells per block, `open_type` = known
## is_open_type() answers (copied).
func _init(snap: PitVolume, nodes: Dictionary[Vector3i, bool], redo: Array[Vector3i],
		flags: Dictionary[Vector3i, PackedByteArray], block: int, open_type: Dictionary[Vector3i, bool]) -> void:
	_v = snap
	_nodes = nodes
	_redo = redo
	_flags = flags
	_block = block
	_per = maxi(1, snap.chunk_cells / block)
	_open_type = open_type.duplicate()


## True if the chunk at `key`, as the untouched pit has it, holds air (above
## the surface, the floor gap, outside the rim) or lies outside the grid
## above it: open air. (Whether it was changed since is checked apart.)
static func is_open_type(v: PitVolume, key: Vector3i) -> bool:
	if key.y >= v.chunk_count.y:
		return true
	if key.x < 0 or key.y < 0 or key.z < 0 or key.x >= v.chunk_count.x or key.z >= v.chunk_count.z:
		return false
	if v.chunk_state(key) != PitOutline.INSIDE:
		return true  # the rim crosses it, or it's all outside (air)
	var y0: int = key.y * v.chunk_cells
	for y: int in range(y0, mini(y0 + v.chunk_cells, v.points.y)):
		if v.rules.row_base[y] > 0.0:
			return true
	return false


## Runs the pass; appends [labels, open chunks, ms] to `out`.
func run(out: Array) -> void:
	var t0: int = Time.get_ticks_usec()
	for key: Vector3i in _redo:
		_flags[key] = _read_flags(key)
	var t_flags: float = (Time.get_ticks_usec() - t0) / 1000.0
	var count: int = _per * _per * _per
	var base: Dictionary[Vector3i, int] = {}
	var next: int = 1  # 0 = the open air
	for key: Vector3i in _nodes:
		base[key] = next
		next += count
	_parent.resize(next)
	for i: int in next:
		_parent[i] = i
	for key: Vector3i in _nodes:
		_join_chunk(key, base)
	var open_root: int = _find(0)
	var labels: Dictionary[Vector3i, PackedInt32Array] = {}
	var open: Dictionary[Vector3i, bool] = {}
	for key: Vector3i in _nodes:
		var flags: PackedByteArray = _flags[key]
		var lab: PackedInt32Array = PackedInt32Array()
		lab.resize(count)
		for b: int in count:
			if flags[b] == 0:
				lab[b] = PitAirMap.SOLID
				continue
			var root: int = _find(base[key] + b)
			lab[b] = PitAirMap.OPEN if root == open_root else root
			if root == open_root:
				open[key] = true
		labels[key] = lab
	out.append_array([labels, open, (Time.get_ticks_usec() - t0) / 1000.0, t_flags, _redo.size(), _nodes.size()])


# Joins the chunk's air blocks with their air neighbours (+x/+y/+z inside the
# grid of nodes) and with the open air next to them.
func _join_chunk(key: Vector3i, base: Dictionary[Vector3i, int]) -> void:
	var flags: PackedByteArray = _flags[key]
	var me: int = base[key]
	var last: int = _per - 1
	for bz: int in _per:
		for by: int in _per:
			for bx: int in _per:
				var b: int = bx + _per * (by + _per * bz)
				if flags[b] == 0:
					continue
				var l: Vector3i = Vector3i(bx, by, bz)
				for axis: int in 3:
					for dir: int in [-1, 1]:
						var n: Vector3i = l
						n[axis] += dir
						if n[axis] >= 0 and n[axis] <= last:
							if dir > 0 and flags[n.x + _per * (n.y + _per * n.z)] != 0:
								_union(me + b, me + n.x + _per * (n.y + _per * n.z))
							continue
						var nkey: Vector3i = key
						nkey[axis] += dir
						if _nodes.has(nkey):
							if dir < 0:
								continue  # joined from that chunk's side
							n[axis] = 0
							var nb: int = n.x + _per * (n.y + _per * n.z)
							if _flags[nkey][nb] != 0:
								_union(me + b, base[nkey] + nb)
						elif _neighbour_open(nkey):
							_union(me + b, 0)


# True if a chunk that is not a node holds open air. (Not a node and changed
# can't happen: every changed chunk is a node.)
func _neighbour_open(key: Vector3i) -> bool:
	var known: Variant = _open_type.get(key)
	if known == null:
		known = is_open_type(_v, key)
		_open_type[key] = known
	return known


# Air flags of one chunk: a block is air if any grid point in it, including
# the far face it shares with the next block, is air.
func _read_flags(key: Vector3i) -> PackedByteArray:
	var c: int = _v.chunk_cells
	var flags: PackedByteArray = PackedByteArray()
	flags.resize(_per * _per * _per)
	var lo: PackedInt32Array = PackedInt32Array()
	var hi: PackedInt32Array = PackedInt32Array()
	lo.resize(c + 1)
	hi.resize(c + 1)
	for i: int in c + 1:
		hi[i] = mini(i / _block, _per - 1)
		lo[i] = hi[i] - 1 if i % _block == 0 and i > 0 and i < c else hi[i]
	if _v.is_changed(key):
		var data: PackedFloat32Array = _v.chunk_data().get(key, PackedFloat32Array())
		if data.is_empty():
			flags.fill(1)  # dug out completely
			return flags
		var i: int = 0
		for z: int in c:
			for y: int in c:
				for x: int in c:
					if data[i] > 0.0:
						_mark(flags, lo, hi, x, y, z)
					i += 1
	# The first plane of the +x, +y and +z neighbours (their points are the
	# far faces of this chunk's last blocks). Unchanged chunks only have these.
	var o: Vector3i = key * c
	for a: int in c + 1:
		for b: int in c + 1:
			if _v.get_point(o.x + c, o.y + a, o.z + b) > 0.0:
				_mark(flags, lo, hi, c, a, b)
			if _v.get_point(o.x + a, o.y + c, o.z + b) > 0.0:
				_mark(flags, lo, hi, a, c, b)
			if _v.get_point(o.x + a, o.y + b, o.z + c) > 0.0:
				_mark(flags, lo, hi, a, b, c)
	return flags


func _mark(flags: PackedByteArray, lo: PackedInt32Array, hi: PackedInt32Array, x: int, y: int, z: int) -> void:
	for bz: int in range(lo[z], hi[z] + 1):
		for by: int in range(lo[y], hi[y] + 1):
			for bx: int in range(lo[x], hi[x] + 1):
				flags[bx + _per * (by + _per * bz)] = 1


func _find(i: int) -> int:
	while _parent[i] != i:
		_parent[i] = _parent[_parent[i]]
		i = _parent[i]
	return i


func _union(a: int, b: int) -> void:
	var ra: int = _find(a)
	var rb: int = _find(b)
	if ra != rb:
		_parent[maxi(ra, rb)] = mini(ra, rb)  # the open air (0) stays the root
