class_name MuseumLayout
extends RefCounted
## Where every exhibit stands in the walk-in museum (pure math, no nodes).
## Museum space: the front wall's middle at floor level is (0, 0, 0), the door
## faces +z (toward the camp) and the halls go back along -z.
## Main hall: the owl's desk inside the door, then three lanes: tables along
## both side walls (small finds, several per table), two rows of podiums
## (medium finds), and large stands down the middle (large finds). Behind it
## the giant finds hall: big plinths in two rows (Avery chose a separate hall).
## Grows with the number of finds (Avery's target: 150 finds + 5 giants):
## when a lane would make the hall longer than max_hall_length, the hall gets
## more lanes of podiums or large stands and grows wider instead.

enum Kind { TABLE, PODIUM, LARGE, GIANT }

## One entry per find: {"definition": SpecimenDefinition, "kind": Kind,
## "position": Vector3 (where the model's bottom centre stands), "facing":
## float (rotation.y of the model and label)}.
var exhibits: Array[Dictionary] = []
## One per table: {"position": Vector3 (floor, centre), "facing": float}.
var tables: Array[Dictionary] = []
## Length of the main hall and the giant finds hall (m, along -z).
var main_length: float = 0.0
var giant_length: float = 0.0
## Inside width of the main hall and the giant finds hall (m).
var hall_width: float = 0.0
var giant_width: float = 0.0
## Rows of podiums (even, half on each side) and lanes of large stands.
var podium_rows: int = 2
var large_lanes: int = 1

var _config: MuseumConfig = null


## Lays out `definitions` (in collection order) with `config`'s numbers.
func _init(config: MuseumConfig, definitions: Array[SpecimenDefinition]) -> void:
	_config = config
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
	large_lanes = _lanes_needed(large.size(), config.large_pitch, 1)
	podium_rows = _lanes_needed(ceili(medium.size() / 2.0), config.podium_pitch, 1) * 2
	hall_width = maxf(config.hall_width, large_lanes * _large_lane() + podium_rows * _podium_lane() + 2.0 * _table_lane())
	giant_width = maxf(config.giant_hall_width, hall_width)
	var lane_end: float = maxf(_lay_tables(small), maxf(_lay_podiums(medium), _lay_large(large)))
	main_length = maxf(lane_end, config.entrance_depth + config.large_pitch) + 1.0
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


## Total length of the building (m).
func total_length() -> float:
	return main_length + giant_length


## Number of exhibits of a kind (tests, debug).
func count(kind: Kind) -> int:
	var n: int = 0
	for entry: Dictionary in exhibits:
		n += 1 if entry["kind"] == kind else 0
	return n


# Fewest lanes that keep `count` stands (pitch apart) within max_hall_length.
func _lanes_needed(count: int, pitch: float, least: int) -> int:
	var room: float = maxf(_config.max_hall_length - _config.entrance_depth - 1.0, pitch)
	var per_lane: int = maxi(floori(room / pitch), 1)
	return maxi(least, ceili(float(count) / float(per_lane)))


# Widths (m) of one lane of each kind, aisle included.
func _large_lane() -> float:
	return _config.large_size.x + 1.6


func _podium_lane() -> float:
	return _config.podium_size.x + 1.8


func _table_lane() -> float:
	return _config.table_size.x + 2.0


# Tables along both side walls, alternating sides; finds spread along each
# table, facing the middle of the hall. Returns how far back the lane goes.
func _lay_tables(defs: Array[SpecimenDefinition]) -> float:
	var per: int = maxi(_config.finds_per_table, 1)
	var table_count: int = ceili(float(defs.size()) / float(per))
	var per_side: int = maxi(ceili(table_count / 2.0), 1)
	var x: float = hall_width * 0.5 - _config.table_size.x * 0.5 - 0.35
	var end: float = 0.0
	for t: int in table_count:
		var side: float = -1.0 if t < per_side else 1.0  # left wall first, in order
		var z: float = -(_config.entrance_depth + (t % per_side) * _config.table_pitch + _config.table_pitch * 0.5)
		var facing: float = PI * 0.5 * -side  # turned toward the middle
		tables.append({"position": Vector3(side * x, 0.0, z), "facing": facing})
		end = maxf(end, -z + _config.table_pitch * 0.5)
		for i: int in per:
			var index: int = t * per + i
			if index >= defs.size():
				break
			var along: float = (float(i) + 0.5) / float(per) - 0.5
			var at: Vector3 = Vector3(side * x, _config.table_size.y, z + along * (_config.table_size.z - 0.3))
			exhibits.append({"definition": defs[index], "kind": Kind.TABLE, "position": at, "facing": facing})
	return end


# Rows of podiums on both sides of the large stands, facing the entrance.
func _lay_podiums(defs: Array[SpecimenDefinition]) -> float:
	var end: float = 0.0
	var per_row: int = maxi(ceili(float(defs.size()) / float(podium_rows)), 1)
	var inner: float = large_lanes * _large_lane() * 0.5 + _podium_lane() * 0.5
	for i: int in defs.size():
		var row: int = i / per_row  # 0, 1 = innermost pair, 2, 3 = next ...
		var side: float = -1.0 if row % 2 == 0 else 1.0
		var x: float = side * (inner + (row / 2) * _podium_lane())
		var z: float = -(_config.entrance_depth + (i % per_row) * _config.podium_pitch + _config.podium_pitch * 0.5)
		exhibits.append({"definition": defs[i], "kind": Kind.PODIUM,
			"position": Vector3(x, _config.podium_size.y, z), "facing": 0.0})
		end = maxf(end, -z + _config.podium_pitch * 0.5)
	return end


# Large stands in lanes down the middle, facing the entrance.
func _lay_large(defs: Array[SpecimenDefinition]) -> float:
	var end: float = 0.0
	var per_lane: int = maxi(ceili(float(defs.size()) / float(large_lanes)), 1)
	for i: int in defs.size():
		var lane: int = i / per_lane
		var x: float = (lane - (large_lanes - 1) * 0.5) * _large_lane()
		var z: float = -(_config.entrance_depth + (i % per_lane) * _config.large_pitch + _config.large_pitch * 0.5)
		exhibits.append({"definition": defs[i], "kind": Kind.LARGE,
			"position": Vector3(x, _config.large_size.y, z), "facing": 0.0})
		end = maxf(end, -z + _config.large_pitch * 0.5)
	return end


# Giant plinths in two rows behind the main hall, facing the arch.
func _lay_giants(defs: Array[SpecimenDefinition]) -> void:
	var rows: int = maxi(ceili(defs.size() / 2.0), 1)
	giant_length = rows * _config.giant_pitch + 2.0
	for i: int in defs.size():
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var x: float = side * _config.giant_row_x if not (i == defs.size() - 1 and i % 2 == 0) else 0.0
		var z: float = -(main_length + 1.0 + (i / 2) * _config.giant_pitch + _config.giant_pitch * 0.5)
		exhibits.append({"definition": defs[i], "kind": Kind.GIANT,
			"position": Vector3(x, _config.giant_size.y, z), "facing": 0.0})
