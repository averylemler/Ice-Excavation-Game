class_name CarveOp
extends RefCounted
## One carve, described so that applying it on any PC gives the identical result.
## In multiplayer only this tiny description is sent, never meshes.
## Positions are in the ice block's LOCAL space (metres).
## Must NOT contain carving math (see carve_brush.gd).

## Tier value that cuts every kind of ice.
const ANY_TIER: int = 1000

var center: Vector3 = Vector3.ZERO
var radius: float = 0.1
var roughness: float = 0.3
var seed: int = 0
## How hard the tool hits, used ONLY to damage the specimen (not for the shape).
var impact: float = 1.0
## Only a specimen within this distance of the chip CENTRE is damaged; the
## rest of the chip clears ice safely. Used ONLY for specimen damage.
var damage_radius: float = 0.03
## Tier of the tool that made the chip. Pit layers that need a higher tier are
## not cut. ANY_TIER (the default) cuts everything (single-block levels, cheats).
var tier: int = ANY_TIER
## True when a heat tool made it: a smooth melt (steam, no chips). Cosmetic only.
var melt: bool = false
## How far (m) the chip blends into the ice already dug around it: where two
## chips meet, the sharp ridge between them is rounded off instead of left as
## a spike. 0 = hard edges (old saves, cheats). See CarveBrush.blend_max().
var blend: float = 0.0
## Passes of "melt the sticking-out bits" after the chip (IceVolume.smooth_bumps):
## thin fins and spikes left between chips are worn down. 0 = none.
var smooth_passes: int = 0


## Builds an op from its fields.
static func create(p_center: Vector3, p_radius: float, p_roughness: float, p_seed: int,
		p_impact: float = 1.0, p_damage_radius: float = 0.03) -> CarveOp:
	var op: CarveOp = CarveOp.new()
	op.impact = p_impact
	op.damage_radius = p_damage_radius
	op.center = p_center
	op.radius = p_radius
	op.roughness = p_roughness
	op.seed = p_seed
	return op


## Serialises for RPC and save files.
func to_dict() -> Dictionary:
	return {"c": center, "r": radius, "o": roughness, "s": seed, "i": impact, "d": damage_radius, "t": tier, "m": melt, "b": blend, "p": smooth_passes}


## Rebuilds an op sent by to_dict().
static func from_dict(data: Dictionary) -> CarveOp:
	var c: Vector3 = data.get("c", Vector3.ZERO)
	var r: float = data.get("r", 0.1)
	var o: float = data.get("o", 0.3)
	var s: int = data.get("s", 0)
	var i: float = data.get("i", 1.0)
	var d: float = data.get("d", 0.03)
	var op: CarveOp = create(c, r, o, s, i, d)
	op.tier = data.get("t", ANY_TIER)
	op.melt = data.get("m", false)
	op.blend = data.get("b", 0.0)
	op.smooth_passes = data.get("p", 0)
	return op


func _to_string() -> String:
	return "CarveOp(c=%s r=%.3f rough=%.2f seed=%d)" % [center, radius, roughness, seed]
