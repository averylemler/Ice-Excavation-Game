class_name PitFindPlan
## Decides WHICH kinds of find go into a new pit (PitLayout decides where).
## Avery's rule: one playthrough never holds every kind of find, but after 2
## to 3 expeditions a player has pretty much surely found them all.
## How:
##  - Each layer holds at most max_kind_share of its pool's kinds, and the
##    whole pit at most max_kind_share of all kinds (so never everything).
##  - Each layer gets at least pool / expeditions_to_find_all spots, even in a
##    Small pit, so the deep layers with few finds still cycle through.
##  - Kinds the team has not collected yet ("wanted", frozen when the pit
##    starts) are picked and placed first; spots left over get kinds already
##    collected. So whatever you missed comes back in the next pit.
##  - Layers pick deepest first (small pools, few spots), so the cap never
##    starves the bottom of the pit.
## Pure function (deterministic for a seed). Must NOT create nodes.


## Picks the mound finds: one per mound, wanted kinds first.
## chosen: kinds already in this pit (updated).
static func mound_picks(config: PitConfig, count: int, wanted: Dictionary, chosen: Dictionary,
		rng: RandomNumberGenerator) -> Array[SpecimenDefinition]:
	var order: Array[SpecimenDefinition] = _ordered(config.mound_find_pool, wanted, chosen, rng)
	var out: Array[SpecimenDefinition] = []
	for i: int in count:
		if order.is_empty():
			break
		var def: SpecimenDefinition = order[i % order.size()]
		chosen[def.id] = true
		out.append(def)
	return out


## The finds for one layer, in placement order: one of each wanted kind, more
## copies of each (PitConfig.missing_find_copies), then kinds already collected, then repeats to fill the spots.
## usable: m2 of ice around camp. chosen: kinds already in this pit (updated).
static func layer_picks(config: PitConfig, layer: PitLayer, usable: float, wanted: Dictionary,
		chosen: Dictionary, rng: RandomNumberGenerator) -> Array[SpecimenDefinition]:
	var out: Array[SpecimenDefinition] = []
	var pool: Array[SpecimenDefinition] = layer.find_pool
	if pool.is_empty():
		return out
	var spots: int = layer_spots(config, layer, usable)
	var kind_cap: int = mini(spots, layer_kind_cap(config, layer))
	var pit_cap: int = pit_kind_cap(config)
	var copies: int = maxi(config.missing_find_copies, 1)
	# Later pits: room for extra copies of the kinds still missing here (up
	# to missing_spots_bonus more spots).
	var missing_here: int = 0
	var has_collected: bool = false  # some kind here was collected before
	for def: SpecimenDefinition in pool:
		if not wanted.has(def.id):
			has_collected = true
		elif not chosen.has(def.id):
			missing_here += 1
	if has_collected:
		spots = maxi(spots, mini(mini(missing_here, kind_cap) * copies, ceili(spots * (1.0 + config.missing_spots_bonus))))
	var mine: Array[SpecimenDefinition] = []  # wanted kinds picked for this layer
	var others: Array[SpecimenDefinition] = []
	for def: SpecimenDefinition in _ordered(pool, wanted, chosen, rng):
		if mine.size() + others.size() >= kind_cap:
			break
		var is_wanted: bool = wanted.has(def.id)
		# A kind the team already has only takes a spot left after every
		# wanted kind here has its copies (so a missing kind is hard to miss).
		if not is_wanted and mine.size() * copies + others.size() >= spots and not (mine.is_empty() and others.is_empty()):
			continue
		if not chosen.has(def.id) and not (mine.is_empty() and others.is_empty()):
			# A new kind must fit under the pit's cap, and one the team already
			# has must also leave room for every wanted kind still to place.
			var room: int = pit_cap - chosen.size()
			if room <= 0 or (not is_wanted and room <= _wanted_left(config, wanted, chosen)):
				continue
		if is_wanted:
			mine.append(def)
		else:
			others.append(def)
		chosen[def.id] = true
	# One of each wanted kind, then more copies of each, then the others, then repeats.
	for copy: int in copies:
		out.append_array(mine)
	out.resize(mini(out.size(), spots))
	out.append_array(others)
	var repeats: Array[SpecimenDefinition] = mine if not mine.is_empty() else others
	var i: int = 0
	while out.size() < spots and not repeats.is_empty():
		out.append(repeats[i % repeats.size()])
		i += 1
	out.resize(mini(out.size(), spots))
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


# The pool shuffled, then sorted: wanted kinds not yet in this pit, then kinds
# already in this pit (a repeat costs no new kind), then the rest.
static func _ordered(pool: Array[SpecimenDefinition], wanted: Dictionary, chosen: Dictionary,
		rng: RandomNumberGenerator) -> Array[SpecimenDefinition]:
	var shuffled: Array[SpecimenDefinition] = []
	var seen: Dictionary = {}
	for def: SpecimenDefinition in pool:
		if not seen.has(def.id):  # a kind listed twice counts once
			seen[def.id] = true
			shuffled.append(def)
	PitLayout.shuffle(shuffled, rng)
	var groups: Array[Array] = [[], [], []]
	for def: SpecimenDefinition in shuffled:
		var group: int = 2
		if wanted.has(def.id) and not chosen.has(def.id):
			group = 0
		elif chosen.has(def.id):
			group = 1
		groups[group].append(def)
	var out: Array[SpecimenDefinition] = []
	for group: Array in groups:
		for def: SpecimenDefinition in group:
			out.append(def)
	return out
