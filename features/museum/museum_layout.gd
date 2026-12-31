class_name MuseumLayout
extends RefCounted
## Where every exhibit stands in the walk-in museum (pure math, no nodes).
## Hall space: straight halls that run back along -z from the main hall's far
## end (0, 0, 0), with the pit on the -x side; HallBend then bends it all round
## the pit's edge. The front door opens into the middle of the main hall.
## Main hall: open floor under the chandelier in the middle, and a wing to each
## side with the same lanes: tables along both walls (small finds, several per
## table), rows of podiums (medium finds), and large stands down the middle
## (large finds). An odd large stand stands in the hall's round end. Past the
## other wing is the giant finds hall: giants at real size on long low stands
## along both walls, facing the middle, and an odd one in its round end.
## Everything else faces the way you come from.
## Grows with the number of finds (Avery's target: 150 finds + 5 giants):
## when a lane would make the hall longer than max_hall_length, the hall gets
## more lanes of podiums or large stands and grows wider instead.

enum Kind { TABLE, PODIUM, LARGE, GIANT }

## One entry per find: {"definition": SpecimenDefinition, "kind": Kind,
## "position": Vector3 (where the model's bottom centre stands), "facing":
## float (rotation.y of the model and label)}. Giants also have "size":
## Vector3 (length, height, depth of their stand) and "turn": float (the
## model's own rotation.y on it).
var exhibits: Array[Dictionary] = []
## One per table: {"position": Vector3 (floor, centre), "facing": float}.
var tables: Array[Dictionary] = []
## Length of the main hall and the giant finds hall (m, along -z).
var main_length: float = 0.0
var giant_length: float = 0.0
## From the giants' arch to the front of the stand in the round end (m).
var centre_front: float = 0.0
## Inside width of the main hall and the giant finds hall (m).
var hall_width: float = 0.0
var giant_width: float = 0.0
## Rows of podiums (even, half on each side) and lanes of large stands.
var podium_rows: int = 2
var large_lanes: int = 1

var _config: MuseumConfig = null
var _tightest: float = INF
var _rows: GiantRows = null


## Lays out `definitions` (in collection order) with `config`'s numbers, for
## a pit-side wall that curves with a radius of `tightest` metres at least:
## things on the inside of the curve stand closer together once bent.
func _init(config: MuseumConfig, definitions: Array[SpecimenDefinition], tightest: float = INF) -> void:
	_config = config
	_tightest = tightest
	var small: Array[SpecimenDefinition] = []
	var medium: Array[SpecimenDefinition] = []
	var large: Array[SpecimenDefinition] = []
	var giants: Array[SpecimenDefinition] = []
	for def: SpecimenDefinition in definitions:
		match kind_of(config, def):
			Kind.TABLE: small.append(def)
			Kind.PODIUM: medium.append(def)
			Kind.LARGE: large.append(def)
			_: giants.append(def)
	large_lanes = _lanes_needed(large.size(), config.large_pitch, config.least_large_lanes)
	podium_rows = _lanes_needed(ceili(medium.size() / 2.0), config.podium_pitch, 1) * 2
	hall_width = maxf(config.hall_width, large_lanes * _large_lane() + podium_rows * _podium_lane() + 2.0 * _table_lane())
	giant_width = maxf(config.giant_hall_width, hall_width)
	var last: SpecimenDefinition = large.pop_back() if large_lanes == 1 and large.size() % 2 == 1 else null
	var wing: float = maxf(_lay_tables(small), maxf(_lay_podiums(medium), _lay_large(large)))
	main_length = (maxf(wing, config.entrance_depth + config.large_pitch) + 0.5) * 2.0
	for entry: Dictionary in exhibits + tables:  # so far measured from the front door
		entry["position"] = (entry["position"] as Vector3) - Vector3(0.0, 0.0, main_length * 0.5)
	if last != null:
		_add(last, Kind.LARGE, Vector3(0.0, config.large_size.y, hall_width * 0.2), PI)
	_lay_giants(giants)


## Which stand a find gets: giant finds on plinths, the rest by the longest
## side of their ice block.
static func kind_of(config: MuseumConfig, def: SpecimenDefinition) -> Kind:
	if def.is_final:
		return Kind.GIANT
	var longest: float = maxf(def.block_size.x, maxf(def.block_size.y, def.block_size.z))
	if longest < config.small_max:
		return Kind.TABLE
	return Kind.PODIUM if longest < config.large_min else Kind.LARGE


## Biggest side (m) a model of this kind is shown at.
static func fit_of(config: MuseumConfig, kind: Kind) -> float:
	match kind:
		Kind.TABLE: return config.small_fit
		Kind.PODIUM: return config.podium_fit
		Kind.LARGE: return config.large_fit
	return config.giant_fit


## Fits the giants to the curve the halls really follow (MuseumSite.bend).
## False when that took a longer hall: ask for a new curve and try again.
func settle(bend: HallBend) -> bool:
	var fits: bool = _rows.settle(bend, main_length)
	_follow_rows()
	return fits


## Length of both halls (m), without their round ends.
func total_length() -> float:
	return main_length + giant_length


## Where the Hearthstar stands: across from the front door.
func hearthstar_spot() -> Vector3:
	return Vector3(hall_width * 0.5 - _config.hearthstar_from_wall, 0.0, -main_length * 0.5)


## Number of exhibits of a kind (tests, debug).
func count(kind: Kind) -> int:
	var n: int = 0
	for entry: Dictionary in exhibits:
		n += 1 if entry["kind"] == kind else 0
	return n


# Fewest lanes that keep `count` stands (pitch apart, half in each wing)
# within max_hall_length.
func _lanes_needed(count: int, pitch: float, least: int) -> int:
	var room: float = maxf(_config.max_hall_length * 0.5 - _config.entrance_depth - 0.5, pitch)
	var per_lane: int = maxi(floori(room / pitch), 1) * 2
	return maxi(least, ceili(float(count) / float(per_lane)))


# How far from the front door the `i`-th stand of a lane is: turn and turn
# about in the two wings, from the door outward. x = distance, y = which wing.
func _spot(i: int, pitch: float) -> Vector2:
	return Vector2(_config.entrance_depth + (i / 2) * pitch + pitch * 0.5, -1.0 if i % 2 == 0 else 1.0)


# The spacing along the hall that is still `pitch` once bent, at `x`.
func _before_bending(x: float, pitch: float) -> float:
	if x >= 0.0 or _tightest == INF:
		return pitch
	var middle: float = _tightest + _config.wall_thickness + hall_width * 0.5
	return pitch * middle / (middle + x)


func _add(def: SpecimenDefinition, kind: Kind, at: Vector3, facing: float) -> void:
	exhibits.append({"definition": def, "kind": kind, "position": at, "facing": facing})


# Widths (m) of one lane of each kind, aisle included.
func _large_lane() -> float:
	return _config.large_size.x + 1.6


func _podium_lane() -> float:
	return _config.podium_size.x + 1.8


func _table_lane() -> float:
	return _config.table_size.x + 2.0


# Tables along both side walls; finds spread along each table, facing the
# middle of the hall. Returns how far from the door the lane goes.
func _lay_tables(defs: Array[SpecimenDefinition]) -> float:
	var per: int = maxi(_config.finds_per_table, 1)
	var x: float = hall_width * 0.5 - _config.table_size.x * 0.5 - 0.35
	var end: float = 0.0
	for t: int in ceili(float(defs.size()) / float(per)):
		var side: float = 1.0 if t % 2 == 0 else -1.0  # the wall you see first, then the pit side
		var pitch: float = _before_bending(side * x, _config.table_pitch)
		var spot: Vector2 = _spot(t / 2, pitch)
		var z: float = spot.x * spot.y
		var facing: float = PI * 0.5 * -side  # turned toward the middle
		tables.append({"position": Vector3(side * x, 0.0, z), "facing": facing})
		end = maxf(end, spot.x + pitch * 0.5)
		for i: int in mini(per, defs.size() - t * per):
			var along: float = (float(i) + 0.5) / float(per) - 0.5
			_add(defs[t * per + i], Kind.TABLE, Vector3(side * x, _config.table_size.y, z + along * (_config.table_size.z - 0.3)), facing)
	return end


# Rows of podiums on both sides of the large stands, facing the front door.
func _lay_podiums(defs: Array[SpecimenDefinition]) -> float:
	var inner: float = large_lanes * _large_lane() * 0.5 + _podium_lane() * 0.5
	var end: float = 0.0
	for i: int in defs.size():
		var row: int = i % podium_rows  # 0, 1 = innermost pair, 2, 3 = next ...
		var x: float = (-1.0 if row % 2 == 0 else 1.0) * (inner + (row / 2) * _podium_lane())
		var spot: Vector2 = _spot(i / podium_rows, _config.podium_pitch)
		_add(defs[i], Kind.PODIUM, Vector3(x, _config.podium_size.y, spot.x * spot.y), 0.0 if spot.y < 0.0 else PI)
		end = maxf(end, spot.x + _config.podium_pitch * 0.5)
	return end


# Large stands in lanes down the middle, facing the front door.
func _lay_large(defs: Array[SpecimenDefinition]) -> float:
	var end: float = 0.0
	for i: int in defs.size():
		var x: float = (i % large_lanes - (large_lanes - 1) * 0.5) * _large_lane()
		var spot: Vector2 = _spot(i / large_lanes, _config.large_pitch)
		_add(defs[i], Kind.LARGE, Vector3(x, _config.large_size.y, spot.x * spot.y), 0.0 if spot.y < 0.0 else PI)
		end = maxf(end, spot.x + _config.large_pitch * 0.5)
	return end


# The giants' places come from GiantRows; the hall is as long as they need.
func _lay_giants(defs: Array[SpecimenDefinition]) -> void:
	_rows = GiantRows.new(_config, defs, giant_width, _tightest)
	for place: Dictionary in _rows.places:
		_add(place["definition"] as SpecimenDefinition, Kind.GIANT, Vector3.ZERO, GiantRows.facing(place["x"] as float))
		exhibits[-1]["size"] = place["size"]
		exhibits[-1]["turn"] = place["turn"]
	_follow_rows()


# Takes the giants' places over from GiantRows (they are the last exhibits).
func _follow_rows() -> void:
	giant_length = _rows.length
	centre_front = _rows.centre_front
	var first: int = exhibits.size() - _rows.places.size()
	for i: int in _rows.places.size():
		var place: Dictionary = _rows.places[i]
		exhibits[first + i]["position"] = Vector3(place["x"] as float, (place["size"] as Vector3).y, -main_length - (place["at"] as float))
