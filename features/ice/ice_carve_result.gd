class_name IceCarveResult
extends RefCounted
## What one carve did: litres removed and which grid points may have changed
## (so only the matching chunks are rebuilt). Plain data.

var litres: float = 0.0
var min_point: Vector3i = Vector3i.ZERO
var max_point: Vector3i = Vector3i.ZERO
