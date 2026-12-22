class_name IceLoad
## One batch of ice in a machine or on a belt, as a plain dictionary (so it
## saves and travels over the network as it is): {"form": int (Form), "layer":
## int (the shallowest pit layer any of it came from), "litres": float,
## "value": float (value litres with every machine's bonus), "raw": float
## (value litres of the plain ice, so Bearville sees the layer it was)}.
## Pure functions. Must NOT change game state.

## LOOSE ice, a pressed BLOCK, a POLISHED block from the top layers, or CLEAR
## ice: a polished block made only of deep ice, the kind sculptures need (Avery).
enum Form { LOOSE, BLOCK, POLISHED, CLEAR }
const FORM_NAMES: PackedStringArray = ["loose ice", "blocks", "polished blocks", "clear ice"]


## A batch from its parts.
static func make(form: int, layer: int, litres: float, value: float, raw: float) -> Dictionary:
	return {"form": form, "layer": layer, "litres": litres, "value": value, "raw": raw}


## Loose ice of `litres` worth `value`: its layer is read from what it is worth.
static func loose(litres: float, value: float) -> Dictionary:
	return make(Form.LOOSE, layer_of(value / litres if litres > 0.0 else 0.0), litres, value, value)


## The deepest pit layer whose ice is worth no more than `rate` per litre. A
## mix counts as the poorer layer, so a little deep ice never passes top ice off as deep.
static func layer_of(rate: float) -> int:
	var best: int = 0
	var layers: Array[PitLayer] = _layers()
	for i: int in layers.size():
		if layers[i].value_multiplier <= rate * 1.001 + 0.001:
			best = i
	return best


## Name of pit layer `layer` ("Blue Ice").
static func layer_name(layer: int) -> String:
	var layers: Array[PitLayer] = _layers()
	return layers[layer].display_name if layer >= 0 and layer < layers.size() else "Ice"


## Number of layers in the pit.
static func layer_count() -> int:
	return _layers().size()


## Litres a machine puts on a belt at once: a load of loose ice, or a whole block.
static func unit(config: AutomationConfig, form: int) -> float:
	return config.load_litres if form == Form.LOOSE else config.block_litres


## What the plain ice in `batch` is worth per litre (EconomyService's layer rate).
static func rate(batch: Dictionary) -> float:
	var litres: float = batch["litres"]
	return (batch["raw"] as float) / litres if litres > 0.0 else -1.0


static func _layers() -> Array[PitLayer]:
	return GameSession.pit.config.layers if GameSession.pit != null else ([] as Array[PitLayer])
