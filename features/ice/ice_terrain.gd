class_name IceTerrain
extends Node3D
## Base class for "a body of ice you can carve". The open pit (PitTerrain) is
## the only one now (the single-block levels were removed 2026-12-07);
## IceService and SpecimenService only talk to this interface.
## Positions are in this node's LOCAL space (finds are its children).
## Subclasses override every method below. Must NOT decide who may carve.

## Emitted on every peer after a chunk's new mesh is swapped in.
signal chunk_rebuilt(chunk_coord: Vector3i)


## Sets the ice shader's detail level (GraphicsPreset.ice_detail: 2 full,
## 1 lighter, 0 lightest) on this terrain's material.
func set_detail(level: int) -> void:
	var mat: ShaderMaterial = get(&"material") as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"detail", level)


## Applies a carve to the data and schedules the touched chunks for rebuild.
func carve(_op: CarveOp) -> IceCarveResult:
	push_error("IceTerrain.carve not implemented")
	return IceCarveResult.new()


## Removes an arbitrary SDF shape (e.g. a find's own space).
## See PitTerrain.subtract_shape.
func subtract_shape(_center: Vector3, _half: Vector3, _shape_distance: Callable) -> IceCarveResult:
	push_error("IceTerrain.subtract_shape not implemented")
	return IceCarveResult.new()


## Signed distance at a local point: negative = ice, positive = air.
func sample(_p: Vector3) -> float:
	return 1.0


## Size of one grid cell in metres.
func cell_size() -> float:
	return 0.04


## Smallest chip radius worth cutting (chips smaller than the grid can't show).
func min_chip_radius() -> float:
	return 0.0


## How hard the ice at a local point is to dig (PitLayer.hardness), 1 = soft.
func hardness_at(_p: Vector3) -> float:
	return 1.0


## Chip size (radius and beam length) in ice of this hardness, as a share of
## the tool's own: a chip there holds 1/hardness of the ice.
static func chip_scale(hardness: float) -> float:
	return pow(1.0 / maxf(hardness, 1.0), 1.0 / 3.0)


## How far (m) a chip of this radius rounds off the dug ice it meets (CarveOp.blend).
func chip_blend(_radius: float) -> float:
	return 0.0


## Passes of fin-and-spike smoothing after each chip (CarveOp.smooth_passes).
func chip_smooth_passes() -> int:
	return 0


## Why a carve with this op removed nothing (e.g. "too hard"), or "" if it was not blocked.
func blocked_message(_op: CarveOp, _result: IceCarveResult) -> String:
	return ""


## Rebuilds every mesh on this thread (load time only).
func rebuild_all_now() -> void:
	pass


## The carved ice as compressed bytes (save files, late-joining players).
## Remeshes everything after a big change (new pit, hollowed finds) without
## stalling if the terrain can: the open pit does it in the background.
func rebuild_soon() -> void:
	rebuild_all_now()


## Terrain bytes for the save (empty: this terrain is rebuilt, not saved).
func to_bytes() -> PackedByteArray:
	return PackedByteArray()


## Restores to_bytes() data and rebuilds. Returns false if it does not fit.
func load_bytes(_data: PackedByteArray) -> bool:
	return false


## Lines for the debug overlay's ice panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray()
