class_name CarveOp
extends RefCounted
## One carve, described so that applying it on any PC gives the identical result.
## In multiplayer only this tiny description is sent, never meshes.
## Positions are in the ice block's LOCAL space (metres).
## Must NOT contain carving math (see carve_brush.gd).

var center: Vector3 = Vector3.ZERO
var radius: float = 0.1
var roughness: float = 0.3
var seed: int = 0
## How hard the tool hits, used ONLY to damage the specimen (not for the shape).
var impact: float = 1.0


## Builds an op from its fields.
static func create(p_center: Vector3, p_radius: float, p_roughness: float, p_seed: int,
		p_impact: float = 1.0) -> CarveOp:
	var op: CarveOp = CarveOp.new()
	op.impact = p_impact
	op.center = p_center
	op.radius = p_radius
	op.roughness = p_roughness
	op.seed = p_seed
	return op


## Serialises for RPC and save files.
func to_dict() -> Dictionary:
	return {"c": center, "r": radius, "o": roughness, "s": seed, "i": impact}


## Rebuilds an op sent by to_dict().
static func from_dict(data: Dictionary) -> CarveOp:
	var c: Vector3 = data.get("c", Vector3.ZERO)
	var r: float = data.get("r", 0.1)
	var o: float = data.get("o", 0.3)
	var s: int = data.get("s", 0)
	var i: float = data.get("i", 1.0)
	return create(c, r, o, s, i)


func _to_string() -> String:
	return "CarveOp(c=%s r=%.3f rough=%.2f seed=%d)" % [center, radius, roughness, seed]
