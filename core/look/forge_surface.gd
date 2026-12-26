class_name ForgeSurface
extends RefCounted
## The triangles MeshForge collects: each one gets the colour and finish
## that are set at that moment, is turned to face the right way, and ends up
## in one mesh. Build with MeshForge, not with this. No game logic.

## Corners flatter than this are drawn round (cosine of the angle).
const ROUND: float = 0.6

## Where the next parts go (moved and turned together).
var _place: Transform3D = Transform3D.IDENTITY
var _color: Color = Color.WHITE
var _surface: Vector2 = Vector2(0.0, 0.5)
var _extra: Vector2 = Vector2.ZERO
var _wears: bool = true
var _points: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _colors: PackedColorArray = PackedColorArray()
var _surfaces: PackedVector2Array = PackedVector2Array()
var _extras: PackedVector2Array = PackedVector2Array()


## The finished mesh.
func mesh(material: Material) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _surfaces
	arrays[Mesh.ARRAY_TEX_UV2] = _extras
	var tool: SurfaceTool = SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.index()
	var out: ArrayMesh = tool.commit()
	out.surface_set_material(0, material)
	return out


## Turn angles in degrees into a rotation.
static func _turn(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees * PI / 180.0)


static func _axis(axis: int, side: float) -> Vector3:
	var v: Vector3 = Vector3.ZERO
	v[axis] = side
	return v


static func _round(p: Vector2, angle: float) -> Vector3:
	return Vector3(sin(angle) * p.x, p.y, cos(angle) * p.x)


static func _flat(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


# The normal where a stretch meets the next: shared if the corner is gentle,
# leaning to the longer stretch, so big flat faces stay flat.
static func _blend(own: Vector2, run: Vector2, next: Vector2) -> Vector2:
	return (run + next).normalized() if next != Vector2.ZERO and own.dot(next.normalized()) > ROUND else own


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, worn: float) -> void:
	_tri(a, b, c, na, nb, nc, worn, worn, worn)
	_tri(a, c, d, na, nc, nd, worn, worn, worn)


# Adds a triangle, turned so its front is on the side the normals point to.
func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, wa: float, wb: float, wc: float) -> void:
	var facing: Vector3 = (c - a).cross(b - a)
	if facing.length_squared() < 1e-20:
		return
	if facing.dot(na + nb + nc) < 0.0:
		_tri(a, c, b, na, nc, nb, wa, wc, wb)
		return
	var turn: Basis = _place.basis.inverse().transposed()
	for v: Array in [[a, na, wa], [b, nb, wb], [c, nc, wc]]:
		_points.append(_place * (v[0] as Vector3))
		_normals.append((turn * (v[1] as Vector3)).normalized())
		_colors.append(Color(_color, v[2] as float if _wears else 0.0))
		_surfaces.append(_surface)
		_extras.append(_extra)
