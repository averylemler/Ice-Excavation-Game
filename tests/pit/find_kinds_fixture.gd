class_name PitKindsFixture
extends RefCounted
## Test helper: a copy of the pit config with stand-in kinds (copies of each
## layer's own finds under new ids) added until there are `target` kinds.
## Each kind is buried at most once per pit, so tests of slot counts and
## spacing use this until the real catalog reaches Avery's ~150 finds.


## Returns a deep copy of base with stand-in kinds up to target kinds in all.
static func with_kinds(base: PitConfig, target: int) -> PitConfig:
	var config: PitConfig = base.duplicate(true) as PitConfig
	config.use_size(base.size_index)
	var total: int = PitFindPlan.all_kinds(config).size()
	var n: int = 0
	while total < target:
		for layer: PitLayer in config.layers:
			if total >= target:
				break
			var original: SpecimenDefinition = layer.find_pool[n % layer.find_pool.size()]
			var copy: SpecimenDefinition = original.duplicate() as SpecimenDefinition
			copy.id = StringName("%s_standin_%d" % [original.id, total])
			layer.find_pool.append(copy)
			total += 1
		n += 1
	return config
