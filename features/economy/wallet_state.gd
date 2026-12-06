class_name WalletState
extends RefCounted
## The team's money (whole dollars, int to avoid rounding bugs) and a short
## history of what changed it. Owned by EconomyService only.

const HISTORY_SIZE: int = 50

var money: int = 0
## Newest last. Each entry: {"delta": int, "reason": StringName, "total": int}
var history: Array[Dictionary] = []


## Records a change. Does NOT validate; EconomyService does that.
func change(delta: int, reason: StringName) -> void:
	money += delta
	history.append({"delta": delta, "reason": reason, "total": money})
	if history.size() > HISTORY_SIZE:
		history.pop_front()


## Pure sell math: how many dollars a pack is worth, and how many litres that
## uses up (any fraction of a dollar stays in the pack).
static func sell_value(litres: float, price_per_litre: float) -> Vector2:
	if litres <= 0.0 or price_per_litre <= 0.0:
		return Vector2.ZERO
	var dollars: int = floori(litres * price_per_litre + 0.0001)
	return Vector2(dollars, minf(dollars / price_per_litre, litres))
