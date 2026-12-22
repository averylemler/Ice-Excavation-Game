class_name CaveInBlocks
extends Node3D
## The blocks of ice of a falling roof: they drop from the roof one after the
## other, first in a ring around the spot, then closer in and higher, until
## whoever stands there is walled in. Cosmetic and only for a couple of
## seconds: the rubble ice (PitTerrain.fill_shape) takes their place.
## Must NOT change game state.

const GRAVITY: float = 9.8
## The last blocks land this long (s) before the fall is over.
const SETTLE: float = 0.25

# Per block: when it lets go (s), where it falls from and lands, its spin.
var _blocks: Array[MeshInstance3D] = []
var _start: PackedFloat32Array = PackedFloat32Array()
var _from: PackedVector3Array = PackedVector3Array()
var _rest: PackedFloat32Array = PackedFloat32Array()
var _spin: PackedVector3Array = PackedVector3Array()
var _age: float = 0.0


## Drops the blocks from a roof `roof` metres over `spot` (world). They stay
## in the open air: an opaque thing inside the ice would show through it.
func drop(terrain: PitTerrain, config: CaveInConfig, spot: Vector3, roof: float) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(spot.snapped(Vector3.ONE * 0.1))
	var meshes: Array[ArrayMesh] = [lump(rng), lump(rng), lump(rng)]
	var looks: Array[StandardMaterial3D] = []
	for shade: float in [-0.12, 0.0, 0.1]:
		var color: Color = ice_color(spot)
		var look: StandardMaterial3D = ShapeKit.mat(color.darkened(-shade) if shade < 0.0 else color.lightened(shade), 0.25)
		look.metallic_specular = 0.8
		looks.append(look)
	var last_start: float = maxf(config.fall_seconds - SETTLE - sqrt(2.0 * roof / GRAVITY), 0.0)
	for i: int in config.block_count:
		var t: float = float(i) / maxi(config.block_count - 1, 1)
		var size: float = rng.randf_range(config.block_size.x, config.block_size.y)
		var angle: float = i * 2.4 + rng.randf_range(-0.3, 0.3)  # golden angle: all sides fill evenly
		var dir: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var out: float = lerpf(config.rubble_radius, 0.55, t) + rng.randf_range(-0.1, 0.1)
		var chest: Vector3 = spot + Vector3.UP * minf(1.1, roof - 0.2)
		var wall: Vector3 = CaveInRoof.hit(terrain, chest, dir, out + size * 0.5)
		if wall != Vector3.INF:
			out = maxf(chest.distance_to(wall) - size * 0.5, 0.4)
		var at: Vector3 = chest + dir * out
		var top: Vector3 = CaveInRoof.hit(terrain, at, Vector3.UP, config.roof_height)
		var high: float = (top.y if top != Vector3.INF else spot.y + roof) - size * 0.45
		var low: float = spot.y + size * 0.35
		var block: MeshInstance3D = ShapeKit.add(self, meshes[i % meshes.size()], looks[i % looks.size()], Vector3.ZERO)
		block.scale = Vector3(1.0, rng.randf_range(0.65, 0.9), rng.randf_range(0.8, 1.1)) * size
		block.rotation = Vector3(rng.randf_range(-PI, PI), rng.randf_range(-PI, PI), 0.0)
		block.visible = false
		_blocks.append(block)
		_start.append(last_start * t)
		_from.append(Vector3(at.x, high, at.z))
		_rest.append(lerpf(low, maxf(high, low), t))
		_spin.append(Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)))


## Ice colour at `spot` (world): a deeper blue further down.
static func ice_color(spot: Vector3) -> Color:
	var depth: float = clampf(-spot.y / 40.0, 0.0, 1.0)
	return Color(0.62, 0.8, 0.94).lerp(Color(0.24, 0.42, 0.7), depth)


## Blocks that have come to rest (tests).
func landed() -> int:
	var count: int = 0
	for i: int in _blocks.size():
		if _blocks[i].visible and is_equal_approx(_blocks[i].global_position.y, _rest[i]):
			count += 1
	return count


func _process(delta: float) -> void:
	_age += delta
	for i: int in _blocks.size():
		var t: float = _age - _start[i]
		if t < 0.0:
			continue
		var y: float = maxf(_from[i].y - 0.5 * GRAVITY * t * t, _rest[i])
		if y > _rest[i]:
			_blocks[i].rotation += _spin[i] * delta
		_blocks[i].visible = true
		_blocks[i].global_position = Vector3(_from[i].x, y, _from[i].z)


## A rough lump of ice about `size` m across: a coarse ball whose corners are
## pushed about, with flat faces.
static func lump(rng: RandomNumberGenerator, size: float = 1.0) -> ArrayMesh:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 7
	sphere.rings = 3
	var source: Array = sphere.get_mesh_arrays()
	var verts: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var moved: Dictionary[Vector3, Vector3] = {}  # the same corner moves the same way in every face
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i: int in index:
		var key: Vector3 = verts[i].snapped(Vector3.ONE * 0.01)
		if not moved.has(key):
			moved[key] = verts[i] * size * rng.randf_range(0.75, 1.25)
		tool.add_vertex(moved[key])
	tool.generate_normals()
	return tool.commit()
