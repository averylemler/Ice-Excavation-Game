class_name IceWeight
## Shows amounts of ice as a weight: pounds by default, kilograms if the
## player picks that in Settings (Avery), always rounded to a whole number.
## The game itself keeps measuring ice in litres; only text is converted.
## Numbers in data/settings/settings_config.tres. Must NOT contain game logic.
##
## Messages sent to another PC (Net.notify_peer) carry tag(litres) instead of
## text, and the HUD turns it into the reader's own unit with expand().

const LBS: int = 0
const KG: int = 1

const _TAG_OPEN: String = "{ice:"
const _CONFIG: SettingsConfig = preload("res://data/settings/settings_config.tres")


## Kilograms of `litres` of ice.
static func kg(litres: float) -> float:
	return litres * _CONFIG.ice_kg_per_litre


## Pounds of `litres` of ice.
static func lbs(litres: float) -> float:
	return kg(litres) * _CONFIG.lbs_per_kg


## Litres of ice that weigh `pounds` (for tunables written in pounds).
static func litres_from_lbs(pounds: float) -> float:
	return pounds / (_CONFIG.lbs_per_kg * _CONFIG.ice_kg_per_litre)


## `litres` in the player's unit, a whole number (no unit name).
static func amount(litres: float) -> int:
	return roundi(kg(litres) if _unit() == KG else lbs(litres))


## Name of the player's unit: "lbs" or "kg".
static func unit_name() -> String:
	return "kg" if _unit() == KG else "lbs"


## Singular unit for prices ("lb" or "kg"), as in "$0.25/lb".
static func per_unit_name() -> String:
	return "kg" if _unit() == KG else "lb"


## 240 L -> "485 lbs" (or "220 kg").
static func text(litres: float) -> String:
	return "%d %s" % [amount(litres), unit_name()]


## "12 / 485 lbs": an amount out of a capacity.
static func of(litres: float, capacity: float) -> String:
	return "%d / %d %s" % [amount(litres), amount(capacity), unit_name()]


## Dollars per litre -> dollars per pound (or kilogram).
static func price_per_unit(dollars_per_litre: float) -> float:
	var per_litre: float = kg(1.0) if _unit() == KG else lbs(1.0)
	return dollars_per_litre / per_litre


## A placeholder for `litres` in a message sent to another PC; expand() turns
## it into text in the reader's unit.
static func tag(litres: float) -> String:
	return "%s%.3f}" % [_TAG_OPEN, litres]


## Replaces every tag() in `message` with text() in this PC's unit.
static func expand(message: String) -> String:
	var start: int = message.find(_TAG_OPEN)
	while start >= 0:
		var close: int = message.find("}", start)
		if close < 0:
			break
		var litres: float = message.substr(start + _TAG_OPEN.length(), close - start - _TAG_OPEN.length()).to_float()
		message = message.substr(0, start) + text(litres) + message.substr(close + 1)
		start = message.find(_TAG_OPEN, start)
	return message


static func _unit() -> int:
	return GameSettings.current().weight_unit
