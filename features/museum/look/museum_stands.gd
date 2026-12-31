class_name MuseumStands
extends RefCounted
## The ice furniture finds stand on: podiums, large stands, the giants'
## low stands and the tables along the walls. Each kind is one mesh, made the
## first time it is asked for and shared by every stand of that kind; giants
## get one each, as long as they are.
## Looks only (MuseumExhibit and MuseumBuilding add what players bump into).

## The plaques in front of big stands: width, height, and distance from the
## stand's edge (m), and how far they lean back (radians).
const LARGE_PLAQUE: Vector3 = Vector3(1.0, 0.6, 0.4)
const GIANT_PLAQUE: Vector3 = Vector3(1.8, 1.0, 0.6)
const PLAQUE_LEAN: float = 0.35

var _config: MuseumConfig = null
var _made: Dictionary[int, ArrayMesh] = {}


## The dais and post of the Hearthstar, origin on the floor.
func hearthstar_base() -> ArrayMesh:
	var ice: HallMesh = HallMesh.new()
	var parts: Array[PackedVector2Array] = HearthstarStand.base_profiles()
	ice.paint(ArchedWall.DEEP).lathe(parts[0], Vector3.ZERO, 48)
	ice.paint(ArchedWall.TRIM).lathe(parts[1], Vector3.ZERO, 32)
	return ice.mesh(_config.ice_material)


func _init(config: MuseumConfig) -> void:
	_config = config


## The stand for a kind of find (MuseumLayout.Kind), origin at its top centre.
## For TABLE: a whole table, origin on the floor.
func mesh_of(kind: int) -> ArrayMesh:
	if not _made.has(kind):
		var ice: HallMesh = HallMesh.new()
		match kind:
			MuseumLayout.Kind.TABLE: _table(ice, _config.table_size)
			MuseumLayout.Kind.PODIUM: _podium(ice, _config.podium_size)
			_: _block(ice, square(_config.large_size), LARGE_PLAQUE)
		_made[kind] = ice.mesh(_config.ice_material)
	return _made[kind]


## The low stand of one giant find: length, height, depth (m).
func giant_mesh(size: Vector3) -> ArrayMesh:
	var ice: HallMesh = HallMesh.new()
	_block(ice, size, GIANT_PLAQUE)
	return ice.mesh(_config.ice_material)


## Length, height and depth of a stand given as side and height.
static func square(size: Vector2) -> Vector3:
	return Vector3(size.x, size.y, size.x)


## Shows the stand for `kind` under `parent` (`size`: of a giant's stand).
func show(parent: Node3D, kind: int, size: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var view: MeshInstance3D = MeshInstance3D.new()
	view.name = "Stand"
	view.mesh = giant_mesh(size) if kind == MuseumLayout.Kind.GIANT else mesh_of(kind)
	parent.add_child(view)
	return view


## Where the text on a plaque starts: just under its top edge, a hair in
## front of it (origin = the stand's top centre).
static func plaque_top(size: Vector3, plaque: Vector3) -> Vector3:
	return _plaque_middle(size, plaque) + Basis(Vector3.RIGHT, -PLAQUE_LEAN) * Vector3(0.0, plaque.y * 0.42, 0.055)


static func _plaque_middle(size: Vector3, plaque: Vector3) -> Vector3:
	return Vector3(0.0, -size.y + plaque.y * 0.5, size.z * 0.5 + plaque.z)


static func _podium(ice: HallMesh, size: Vector2) -> void:
	var w: float = size.x
	var h: float = size.y
	ice.paint(ArchedWall.DEEP)
	ice.box(Vector3(w + 0.14, 0.12, w + 0.14), Vector3(0.0, -h + 0.06, 0.0))
	ice.paint(ArchedWall.TRIM)
	ice.taper_box(Vector3(w + 0.06, 0.08, w + 0.06), Vector2(w - 0.1, w - 0.1), Vector3(0.0, -h + 0.16, 0.0))
	ice.paint(ArchedWall.WALL)
	ice.box(Vector3(w - 0.12, h - 0.3, w - 0.12), Vector3(0.0, -h * 0.5, 0.0))
	ice.paint(ArchedWall.DEEP)  # the dark panel the label is read against
	ice.box(Vector3(w - 0.22, h * 0.52, 0.02), Vector3(0.0, -h * 0.42, w * 0.5 - 0.055))
	ice.paint(ArchedWall.TRIM)
	ice.taper_box(Vector3(w - 0.12, 0.08, w - 0.12), Vector2(w + 0.04, w + 0.04), Vector3(0.0, -0.12, 0.0))
	ice.box(Vector3(w + 0.04, 0.08, w + 0.04), Vector3(0.0, -0.04, 0.0))


# A low, wide stand of two steps, with a tilted plaque in front of it.
static func _block(ice: HallMesh, size: Vector3, plaque: Vector3) -> void:
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	ice.paint(ArchedWall.DEEP)
	ice.taper_box(Vector3(w, h * 0.45, d), Vector2(w - 0.06, d - 0.06), Vector3(0.0, -h * 0.775, 0.0))
	ice.paint(ArchedWall.TRIM)
	ice.taper_box(Vector3(w - 0.24, h * 0.55, d - 0.24), Vector2(w - 0.32, d - 0.32), Vector3(0.0, -h * 0.275, 0.0))
	ice.paint(ArchedWall.PLAQUE)
	ice.place = Transform3D(Basis(Vector3.RIGHT, -PLAQUE_LEAN), _plaque_middle(size, plaque))
	ice.box(Vector3(plaque.x, plaque.y, 0.08), Vector3.ZERO)
	ice.paint(ArchedWall.TRIM)
	ice.box(Vector3(plaque.x + 0.1, plaque.y + 0.1, 0.05), Vector3(0.0, 0.0, -0.05))
	ice.place = Transform3D.IDENTITY


# A long table: a thick clear top on turned legs, long side along z.
static func _table(ice: HallMesh, s: Vector3) -> void:
	ice.paint(ArchedWall.TRIM)
	ice.box(Vector3(s.x, 0.09, s.z), Vector3(0.0, s.y - 0.045, 0.0))
	ice.paint(ArchedWall.DEEP)
	ice.box(Vector3(s.x - 0.1, 0.2, s.z - 0.1), Vector3(0.0, s.y - 0.19, 0.0))
	ice.paint(ArchedWall.WALL)
	for x: float in [-s.x * 0.5 + 0.13, s.x * 0.5 - 0.13]:
		for z: float in [-s.z * 0.5 + 0.13, s.z * 0.5 - 0.13]:
			ice.lathe(PackedVector2Array([Vector2(0.07, 0.0), Vector2(0.09, 0.05), Vector2(0.045, 0.14), Vector2(0.08, s.y * 0.5),
					Vector2(0.05, s.y - 0.34), Vector2(0.09, s.y - 0.29)]), Vector3(x, 0.0, z), 10)
