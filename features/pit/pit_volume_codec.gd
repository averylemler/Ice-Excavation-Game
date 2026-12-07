class_name PitVolumeCodec
## Turns the pit's changed ice chunks into compressed bytes and back, for save
## files and for sending the whole dig to a player who joins.
## Format: 8-byte uncompressed size, then zstd of var_to_bytes({points, cells,
## keys, air, data}). Pure functions. Must NOT carve or mesh.


## The volume's changed chunks as bytes.
static func encode(volume: PitVolume) -> PackedByteArray:
	var keys: PackedInt32Array = PackedInt32Array()
	var air: PackedInt32Array = PackedInt32Array()
	var data: PackedFloat32Array = PackedFloat32Array()
	var chunks: Dictionary[Vector3i, PackedFloat32Array] = volume.chunk_data()
	for key: Vector3i in chunks:
		var values: PackedFloat32Array = chunks[key]
		var target: PackedInt32Array = air if values.is_empty() else keys
		target.append_array(PackedInt32Array([key.x, key.y, key.z]))
		data.append_array(values)
	var raw: PackedByteArray = var_to_bytes({"points": volume.points, "cells": volume.chunk_cells,
			"keys": keys, "air": air, "data": data})
	var out: PackedByteArray = PackedByteArray()
	out.resize(8)
	out.encode_s64(0, raw.size())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## Loads encode() bytes into the volume. Returns false (volume unchanged) if
## the bytes are damaged or belong to a pit of another size.
static func decode(volume: PitVolume, bytes: PackedByteArray) -> bool:
	if bytes.size() < 8:
		return false
	var raw_size: int = bytes.decode_s64(0)
	var raw: PackedByteArray = bytes.slice(8).decompress(raw_size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != raw_size:
		return false
	var parsed: Variant = bytes_to_var(raw)
	if not parsed is Dictionary:
		return false
	var packed: Dictionary = parsed
	if packed.get("points", Vector3i.ZERO) != volume.points or packed.get("cells", 0) != volume.chunk_cells:
		return false
	var keys: PackedInt32Array = packed.get("keys", PackedInt32Array())
	var air: PackedInt32Array = packed.get("air", PackedInt32Array())
	var data: PackedFloat32Array = packed.get("data", PackedFloat32Array())
	var per_chunk: int = volume.chunk_cells * volume.chunk_cells * volume.chunk_cells
	if data.size() != keys.size() / 3 * per_chunk:
		return false
	var chunks: Dictionary[Vector3i, PackedFloat32Array] = {}
	for k: int in keys.size() / 3:
		chunks[Vector3i(keys[k * 3], keys[k * 3 + 1], keys[k * 3 + 2])] = data.slice(k * per_chunk, (k + 1) * per_chunk)
	for k: int in air.size() / 3:
		chunks[Vector3i(air[k * 3], air[k * 3 + 1], air[k * 3 + 2])] = PackedFloat32Array()
	volume.set_chunk_data(chunks)
	return true
