class_name PitRegion
extends IceVolume
## A small dense copy of part of the pit's ice (PitVolume.extract()), so the
## existing IceMesher and IceVolume.remove_loose_pieces() work on it unchanged.
## Positions are in pit space (origin = position of the region's first point).
## Must NOT be kept around: it is a scratch copy for one carve or one mesh.

## Cuts this many cells below the surface are fully frosty.
const FROST_FULL_DEPTH_CELLS: float = 0.3
## Surfaces tilted this much from flat (1 - normal.y) are fully frosty.
const FROST_FULL_TILT: float = 0.05

## Pit-space height of the original ice surface.
var surface_y: float = 0.0
## Raised mounds on that surface (PitMounds).
var mounds: Array[AABB] = []
## Pit-space bottom of each layer (top layer first) and its shader shade.
var layer_bottoms: PackedFloat32Array = PackedFloat32Array()
var layer_shades: PackedFloat32Array = PackedFloat32Array()


## Dense copy of `volume`'s grid points lo..hi (inclusive, clamped to the grid).
## Use PitVolume.extract().
static func from_volume(volume: PitVolume, lo: Vector3i, hi: Vector3i) -> PitRegion:
	var grid: Vector3i = volume.points
	var cell: float = volume.cell_size
	var rules: PitRules = volume.rules
	var limit: float = volume.clamp_limit()
	var chunks: Dictionary[Vector3i, PackedFloat32Array] = volume.chunk_data()
	var columns: Vector3i = volume.chunk_count
	lo = lo.clamp(Vector3i.ZERO, grid - Vector3i.ONE)
	hi = hi.clamp(Vector3i.ZERO, grid - Vector3i.ONE)
	var region: PitRegion = PitRegion.new()
	region.cell_size = cell
	region.padding_cells = 0
	region.block_size = Vector3(grid - Vector3i.ONE) * cell
	region.points = hi - lo + Vector3i.ONE
	region.origin = Vector3(lo) * cell
	region.surface_y = volume.surface_y
	region.mounds = rules.mounds
	region.layer_bottoms = rules.layer_bottoms
	region.layer_shades = rules.layer_shades
	# Built by appending whole row pieces (native copies), not point by point:
	# meshing extracts thousands of points per chunk on worker threads.
	region.values = PackedFloat32Array()
	var c: int = volume.chunk_cells
	var air_row: PackedFloat32Array = PackedFloat32Array()
	air_row.resize(c)
	air_row.fill(limit)
	var flat_row: PackedFloat32Array = PackedFloat32Array()
	flat_row.resize(c)
	var states: PackedByteArray = volume.chunk_states()
	for z: int in range(lo.z, hi.z + 1):
		var cz: int = z / c
		var lz: int = z - cz * c
		for y: int in range(lo.y, hi.y + 1):
			var cy: int = y / c
			var row: int = c * ((y - cy * c) + c * lz)
			var flat: float = rules.row_base[y]
			flat_row.fill(flat)
			var x: int = lo.x
			while x <= hi.x:
				var cx: int = x / c
				var seg_end: int = mini(hi.x, cx * c + c - 1)
				var from: int = x - cx * c
				var to: int = seg_end - cx * c + 1
				var key: Vector3i = Vector3i(cx, cy, cz)
				if not chunks.has(key):
					var state: int = states[cx + columns.x * (cy + columns.y * cz)]
					if state == PitOutline.INSIDE:
						region.values.append_array(flat_row.slice(from, to))
					elif state == PitOutline.OUTSIDE:
						region.values.append_array(air_row.slice(from, to))
					else:
						for gx: int in range(x, seg_end + 1):
							region.values.append(maxf(flat, rules.outline_at(gx, y, z)))
				else:
					var data: PackedFloat32Array = chunks[key]
					if data.is_empty():
						region.values.append_array(air_row.slice(from, to))
					else:
						region.values.append_array(data.slice(row + from, row + to))
				x = seg_end + 1
	return region


## The untouched pit is flat ice up to surface_y, so cut surfaces are frosty
## everywhere below it (see IceMesher frost).
func original_distance(p: Vector3) -> float:
	return PitMounds.surface_distance(p, surface_y, mounds) if not mounds.is_empty() else p.y - surface_y


## Any cut in the pit is frosty: even a shallow scratch (a glassy facet inside
## a frosty dig looked like a hole and flashed reflections, BUGS B-007). Only
## the untouched flat top stays glassy: at the surface and facing straight up.
func frost_at(p: Vector3, normal: Vector3) -> float:
	var depth: float = clampf(-original_distance(p) / (FROST_FULL_DEPTH_CELLS * cell_size), 0.0, 1.0)
	for mound: AABB in mounds:
		if mound.grow(PitMounds.BLEND + cell_size).has_point(p):
			return depth  # a mound's own sides are not flat; depth alone decides
	var tilt: float = clampf((1.0 - normal.y) / FROST_FULL_TILT, 0.0, 1.0)
	return maxf(depth, tilt)


## Shade of the layer at p, for the shader.
func layer_shade(p: Vector3) -> float:
	for i: int in layer_bottoms.size():
		if p.y >= layer_bottoms[i]:
			return layer_shades[i]
	return layer_shades[layer_shades.size() - 1] if not layer_shades.is_empty() else 0.0
