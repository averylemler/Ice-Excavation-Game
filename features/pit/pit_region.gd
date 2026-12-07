class_name PitRegion
extends IceVolume
## A small dense copy of part of the pit's ice (PitVolume.extract()), so the
## existing IceMesher and IceVolume.remove_loose_pieces() work on it unchanged.
## Positions are in pit space (origin = position of the region's first point).
## Must NOT be kept around: it is a scratch copy for one carve or one mesh.

## Pit-space height of the original ice surface.
var surface_y: float = 0.0
## Pit-space bottom of each layer (top layer first) and its shader shade.
var layer_bottoms: PackedFloat32Array = PackedFloat32Array()
var layer_shades: PackedFloat32Array = PackedFloat32Array()


## The untouched pit is flat ice up to surface_y, so cut surfaces are frosty
## everywhere below it (see IceMesher frost).
func original_distance(p: Vector3) -> float:
	return p.y - surface_y


## Shade of the layer at p, for the shader.
func layer_shade(p: Vector3) -> float:
	for i: int in layer_bottoms.size():
		if p.y >= layer_bottoms[i]:
			return layer_shades[i]
	return layer_shades[layer_shades.size() - 1] if not layer_shades.is_empty() else 0.0
