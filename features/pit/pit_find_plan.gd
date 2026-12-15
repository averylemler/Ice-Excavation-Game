class_name PitFindPlan
## Decides WHICH kinds of find go into a new pit (PitLayout decides where).
## Avery's rule: one playthrough never holds every kind of find, but after 2
## to 3 expeditions a player has pretty much surely found them all.
## How:
##  - Each layer holds at most max_kind_share of its pool's kinds, and the
##    whole pit at most max_kind_share of all kinds (so never everything).
##  - Each layer gets at least pool / expeditions_to_find_all spots, even in a
##    Small pit, so the deep layers with few finds still cycle through.
##  - Each kind is buried at most once per pit (Avery: no duplicates in a
##    level), mounds included. A layer with more spots than unused kinds in
##    its pool gets fewer finds; more kinds (Avery's target is about 150)
##    fill those spots without any change here.
##  - Kinds the team has not collected yet ("wanted", frozen when the pit
##    starts) are picked and placed first; spots left over get kinds already
##    collected. So whatever you missed comes back in the next pit.
##  - Layers pick deepest first (small pools, few spots), so the cap never
##    starves the bottom of the pit.
## Pure function (deterministic for a seed). Must NOT create nodes.


## Picks the mound finds: one per mound, wanted kinds first, each kind at
## most once in the pit (fewer mound finds than mounds when the pool runs out).
## chosen: kinds already in this pit (updated).
static func mound_picks(config: PitConfig, count: int, wanted: Dictionary, chosen: Dictionary,
		rng: RandomNumberGenerator) -> Array[SpecimenDefinition]:
	var out: Array[SpecimenDefinition] = []
	for def: SpecimenDefinition in _ordered(config.mound_find_pool, wanted, chosen, rng):
		if out.size() >= count:
			break
		chosen[def.id] = true
		out.append(def)
	return out


## The finds for one layer, in placement order: wanted kinds first, then kinds
## already collected. Each kind is buried at most once in the whole pit
## (Avery: no duplicates in a level), so a layer whose pool has fewer unused
## kinds than spots gets fewer finds instead of repeats.
## usable: m2 of ice around camp. chosen: kinds already in this pit (updated).
static func layer_picks(config: PitConfig, layer: PitLayer, usable: float, wanted: Dictionary,
		chosen: Dictionary, rng: RandomNumberGenerator) -> Array[SpecimenDefinition]:
	var out: Array[SpecimenDefinition] = []
	var spots: int = layer_spots(config, layer, usable)
	var kind_cap: int = mini(spots, layer_kind_cap(config, layer))
	var pit_cap: int = pit_kind_cap(config)
	for def: SpecimenDefinition in _ordered(layer.find_pool, wanted, chosen, rng):
		if out.size() >= kind_cap:
			break
		# Every kind after a layer's first must fit under the pit's cap, and one
		# the team already has must also leave room for every wanted kind left.
		if not out.is_empty():
			var room: int = pit_cap - chosen.size()
			if room <= 0 or (not wanted.has(def.id) and room <= _wanted_left(config, wanted, chosen)):
				continue
		out.append(def)
		chosen[def.id] = true
	return out


## Spots in a layer: its spacing count, but never fewer than its pool split
## over expeditions_to_find_all.
static func layer_spots(config: PitConfig, layer: PitLayer, usable: float) -> int:
	var least: int = ceili(float(layer.find_pool.size()) / float(maxi(config.expeditions_to_find_all, 1)))
	return maxi(PitLayout.find_count(layer, usable), least)


## Most kinds one layer may hold in one pit.
static func layer_kind_cap(config: PitConfig, layer: PitLayer) -> int:
	var n: int = layer.find_pool.size()
	var least: int = ceili(float(n) / float(maxi(config.expeditions_to_find_all, 1)))
	return maxi(least, floori(n * config.max_kind_share))


## Most kinds the whole pit may hold (a share of every kind in the layers and mounds).
static func pit_kind_cap(config: PitConfig) -> int:
	return maxi(1, floori(all_kinds(config).size() * config.max_kind_share))


## Every kind of find that can be buried in the layers or mounds (id -> def).
static func all_kinds(config: PitConfig) -> Dictionary[StringName, SpecimenDefinition]:
	var out: Dictionary[StringName, SpecimenDefinition] = {}
	for def: SpecimenDefinition in config.mound_find_pool:
		out[def.id] = def
	for layer: PitLayer in config.layers:
		for def: SpecimenDefinition in layer.find_pool:
			out[def.id] = def
	return out


# Wanted kinds (in the layers or mounds) not yet in this pit.
static func _wanted_left(config: PitConfig, wanted: Dictionary, chosen: Dictionary) -> int:
	var n: int = 0
	for id: StringName in all_kinds(config):
		if wanted.has(id) and not chosen.has(id):
			n += 1
	return n


# The pool's kinds not yet in this pit, shuffled, then sorted: wanted kinds
# first, then the rest.
static func _ordered(pool: Array[SpecimenDefinition], wanted: Dictionary, chosen: Dictionary,
		rng: RandomNumberGenerator) -> Array[SpecimenDefinition]:
	var shuffled: Array[SpecimenDefinition] = []
	var seen: Dictionary = {}
	for def: SpecimenDefinition in pool:
		if not seen.has(def.id) and not chosen.has(def.id):  # a kind listed twice counts once
			seen[def.id] = true
			shuffled.append(def)
	PitLayout.shuffle(shuffled, rng)
	var first: Array[SpecimenDefinition] = []
	var rest: Array[SpecimenDefinition] = []
	for def: SpecimenDefinition in shuffled:
		if wanted.has(def.id):
			first.append(def)
		else:
			rest.append(def)
	first.append_array(rest)
	return first
