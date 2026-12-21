class_name AutomationSaves
## Reads older "hopper" and "conveyor" save sections (one Hopper, one Block
## Compactor) as the newer lists (many of each, Avery). The machines a save
## already had stay built. No schema bump: a section with the new keys is
## returned as it is (DECISIONS "Many conveyor systems"). Pure functions.
## Must NOT change game state.


## A "hopper" section in the newer form: {"hoppers": [...], "next_id", "values"}.
static func hopper(data: Dictionary) -> Dictionary:
	if data.has("hoppers") or not data.get("placed", false):
		return data
	var litres: float = data.get("litres", 0.0)
	var value: float = data.get("value", 0.0)
	return {"hoppers": [{"id": 1, "pos": data.get("pos", Vector3.ZERO), "yaw": data.get("yaw", 0.0),
		"litres": litres, "mode": data.get("mode", 0)}], "next_id": 2, "values": {1: value}}


## A "conveyor" section in the newer form: {"belts", "compactors", "chutes",
## "next_id", "fill_value", "stock_value"}.
static func conveyor(data: Dictionary) -> Dictionary:
	if data.has("compactors") or data.is_empty():
		return data
	var result: Dictionary = {"belts": data.get("belts", []), "compactors": [], "chutes": [], "next_id": 1,
		"fill_value": {}, "stock_value": {}}
	if data.get("compactor", false):
		result["compactors"] = [{"id": 1, "pos": data.get("pos", Vector3.ZERO), "yaw": data.get("yaw", 0.0),
			"litres": data.get("litres", 0.0), "stock": data.get("stock", 0.0)}]
		result["next_id"] = 2
		result["fill_value"] = {1: data.get("value", 0.0)}
		result["stock_value"] = {1: data.get("stock_value", 0.0)}
	return result
