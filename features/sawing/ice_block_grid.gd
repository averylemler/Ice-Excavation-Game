class_name IceBlockGrid
extends IceVolume
## The grid of one ice block (IceBlock): an IceVolume whose whole surface
## reads as freshly sawn ice (frosty) in the tint of the layer it came from,
## for IceMesher. Positions are in pit space. Must NOT hold game state.

## How frosty every face looks (sawn ice is cloudy, not glassy).
const SAWN_FROST: float = 0.7

## Layer tint for the shader (PitRegion.layer_shade of where it was cut).
var shade: float = 0.0


## Overrides IceVolume.frost_at(): every face of a block was sawn.
func frost_at(_p: Vector3, _normal: Vector3) -> float:
	return SAWN_FROST


## Overrides IceVolume.layer_shade().
func layer_shade(_p: Vector3) -> float:
	return shade
