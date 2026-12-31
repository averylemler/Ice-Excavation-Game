class_name VillageBuildings
## The catalogue of Bearville's buildings: their ids, sizes, and what each is
## made of (VillageParts, bottom to top, so showing the first ice blocks looks
## like building it up). The shapes themselves are in VillageHomes,
## VillageLandmarks and VillageTall. Pure math. Must NOT create nodes.

## Building ids. Homes: igloo, big_igloo, ice_house. Special buildings:
## fire_pit, town_square, ice_tower, lodge, great_hall (tower: an older,
## smaller tower kept for old saves). The rest are the tall buildings and the
## stadium, whose shapes are in VillageTall.
const KINDS: Array[StringName] = [&"igloo", &"big_igloo", &"ice_house", &"fire_pit", &"town_square",
		&"ice_tower", &"lodge", &"great_hall", &"tower", &"townhouse", &"apartments", &"clock_tower",
		&"high_rise", &"skyscraper", &"crystal_tower", &"frost_spire", &"stadium"]
## Homes (a bear family may move in next to one).
const HOMES: Array[StringName] = [&"igloo", &"big_igloo", &"ice_house"]
## Where posters hang on the lodge's front wall, left and right of the door
## (in the building's space), and its sign above the door.
const LODGE_POSTERS: Array[Vector3] = [Vector3(-1.5, 1.12, 1.42), Vector3(1.5, 1.12, 1.42)]
const LODGE_SIGN: Vector3 = Vector3(0.0, 1.98, 1.84)


## Everything a building of kind `kind` is made of, bottom to top.
static func parts(kind: StringName) -> VillageParts:
	if kind in VillageTall.KINDS:
		var tall: VillageParts = VillageTall.build(kind)
		tall.sort_up()
		return tall
	var p: VillageParts = VillageParts.new()
	match kind:
		&"big_igloo":
			VillageHomes.igloo(p, 1.75, 0.8)
		&"ice_house":
			VillageHomes.house(p)
		&"lodge":
			VillageHomes.lodge(p)
		&"tower", &"ice_tower":
			VillageLandmarks.ice_tower(p)
		&"fire_pit":
			VillageLandmarks.fire_pit(p)
		&"town_square":
			VillageLandmarks.town_square(p, footprint(kind))
		&"great_hall":
			VillageLandmarks.great_hall(p)
		_:
			VillageHomes.igloo(p, 1.25, 0.55)
	p.sort_up()
	return p


## Ice blocks of a building of kind `kind`, bottom to top.
static func blocks(kind: StringName) -> Array[Transform3D]:
	return parts(kind).blocks


## Radius (m) of the circle the building stands in (for its collision).
static func footprint(kind: StringName) -> float:
	if kind in VillageTall.KINDS:
		return VillageTall.FOOTPRINT[kind]
	match kind:
		&"big_igloo": return 1.8
		&"ice_house": return 1.6
		&"tower": return 1.0
		&"ice_tower": return 1.35
		&"lodge": return 2.6
		&"fire_pit": return 0.9
		&"town_square": return 4.0
		&"great_hall": return 2.9
	return 1.3


## Height (m) of the building's top (for the family and the collision).
static func height(kind: StringName) -> float:
	if kind in VillageTall.KINDS:
		return VillageTall.HEIGHT[kind]
	match kind:
		&"big_igloo": return 1.8
		&"ice_house": return 3.1
		&"tower": return 7.75
		&"ice_tower": return 7.75
		&"lodge": return 3.8
		&"fire_pit": return 0.6
		&"town_square": return 0.1
		&"great_hall": return 5.4
	return 1.3
