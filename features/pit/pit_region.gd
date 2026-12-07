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
