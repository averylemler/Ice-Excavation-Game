class_name StatBlock
## Pure math: base stats + upgrade modifiers -> final stats.
## Rule: final = (base + sum of adds) * product of multiplies.
## No state, no nodes. Fully unit-tested (tests/upgrades/test_stat_block.gd).


## Returns a new dictionary with every modifier applied to the base stats.
## Modifiers for stats not present in `base` are ignored.
static func apply(base: Dictionary[StringName, float], modifiers: Array[StatModifier]) -> Dictionary[StringName, float]:
	var adds: Dictionary[StringName, float] = {}
	var mults: Dictionary[StringName, float] = {}
	for mod: StatModifier in modifiers:
		adds[mod.stat] = adds.get(mod.stat, 0.0) + mod.add
		mults[mod.stat] = mults.get(mod.stat, 1.0) * mod.multiply
	var out: Dictionary[StringName, float] = {}
	for stat: StringName in base:
		out[stat] = (base[stat] + adds.get(stat, 0.0)) * mults.get(stat, 1.0)
	return out
