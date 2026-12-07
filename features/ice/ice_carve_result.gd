class_name IceCarveResult
extends RefCounted
## What one carve did: litres removed, what that ice is worth, and which grid
## points may have changed (so only the matching chunks are rebuilt). Plain data.

## Ice cut out by the chip itself.
var litres: float = 0.0
## Ice from small loose pieces that broke free and were collected (see
## IceVolume.remove_loose_pieces). Already included in total_litres().
var loose_litres: float = 0.0
var loose_pieces: int = 0
## Litres weighted by how valuable the ice was (deeper pit layers are worth
## more). Equal to total_litres() in the single-block levels. This is what
## the pack's "value" grows by and what selling pays for.
var value_litres: float = 0.0
## Grid points the chip touched but could not cut (ice too hard for the tool,
## or rock). Used to tell the player why nothing happened.
var blocked_points: int = 0
## Grid points that may have changed (terrain-specific grid coordinates).
var min_point: Vector3i = Vector3i.ZERO
var max_point: Vector3i = Vector3i.ZERO
## The same range in the terrain's local space (metres), for finds to recheck.
var area: AABB = AABB()


## Everything this carve removed (chip + loose pieces).
func total_litres() -> float:
	return litres + loose_litres
