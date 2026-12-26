class_name VillageBlockMesh
## The few meshes every building in Bearville is stacked from: a block with
## rounded edges, the same block for far away, a pillow of snow and an icicle.
## The shaders stretch them (look/block_shape.gdshaderinc explains the
## coordinates). Made once and shared. No game logic.

static var _near: ArrayMesh = null
static var _far: ArrayMesh = null
static var _pillow: ArrayMesh = null
static var _icicle: CylinderMesh = null


## A block with rounded edges (44 triangles), for up close.
static func near() -> ArrayMesh:
	if _near == null:
		var s: SurfaceTool = _begin()
		for axis: int in 3:
			for side: float in [-1.0, 1.0]:
				_grid(s, axis, side, [-0.25, 0.25])
		for axis: int in 3:  # the four edges along each axis
			for one: float in [-1.0, 1.0]:
				for two: float in [-1.0, 1.0]:
					var u: int = (axis + 1) % 3
					var v: int = (axis + 2) % 3
					var a: Array[Vector3] = []
					for end: float in [-0.25, 0.25]:
						for on_u: bool in [true, false]:
							var p: Vector3 = Vector3.ZERO
							p[axis] = end
							p[u] = one * (0.5 if on_u else 0.25)
							p[v] = two * (0.25 if on_u else 0.5)
							a.append(p)
					_quad(s, a[0], a[1], a[3], a[2])
		for i: int in 8:
			var c: Vector3 = Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0) * 0.25
			_triangle(s, Vector3(c.x * 2.0, c.y, c.z), Vector3(c.x, c.y * 2.0, c.z), Vector3(c.x, c.y, c.z * 2.0))
		_near = s.commit()
	return _near


## The same block with sharp edges (12 triangles).
static func far() -> ArrayMesh:
	if _far == null:
		var s: SurfaceTool = _begin()
		for axis: int in 3:
			for side: float in [-1.0, 1.0]:
				_grid(s, axis, side, [-0.5, 0.5])
		_far = s.commit()
	return _far


## A block with enough points to be soft and lumpy (snow).
static func pillow() -> ArrayMesh:
	if _pillow == null:
		var s: SurfaceTool = _begin()
		for axis: int in 3:
			for side: float in [-1.0, 1.0]:
				_grid(s, axis, side, [-0.5, -0.4, -0.25, -0.1, 0.1, 0.25, 0.4, 0.5])
		_pillow = s.commit()
	return _pillow


## An icicle that hangs down from its middle top (1 m long, 1 m wide).
static func icicle() -> CylinderMesh:
	if _icicle == null:
		_icicle = CylinderMesh.new()
		_icicle.top_radius = 0.5
		_icicle.bottom_radius = 0.02
		_icicle.height = 1.0
		_icicle.radial_segments = 6
		_icicle.rings = 1
		_icicle.cap_bottom = false
	return _icicle


static func _begin() -> SurfaceTool:
	var s: SurfaceTool = SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	return s


# One side of the block, cut along `lines` both ways.
static func _grid(s: SurfaceTool, axis: int, side: float, lines: Array[float]) -> void:
	var u: int = (axis + 1) % 3
	var v: int = (axis + 2) % 3
	var normal: Vector3 = Vector3.ZERO
	normal[axis] = side
	for i: int in lines.size() - 1:
		for j: int in lines.size() - 1:
			var c: Array[Vector3] = []
			for at: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var p: Vector3 = Vector3.ZERO
				p[axis] = side * 0.5
				p[u] = lines[at.x]
				p[v] = lines[at.y]
				c.append(p)
			_quad(s, c[0], c[1], c[2], c[3], normal)


static func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3 = Vector3.ZERO) -> void:
	_triangle(s, a, b, c, normal)
	_triangle(s, a, c, d, normal)


# Adds a triangle facing away from the block's middle.
static func _triangle(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3 = Vector3.ZERO) -> void:
	var turned: bool = (b - a).cross(c - a).dot(a + b + c) > 0.0  # Godot draws clockwise ones
	for p: Vector3 in ([a, c, b] if turned else [a, b, c]):
		s.set_normal(normal if normal != Vector3.ZERO else p.normalized())
		s.add_vertex(p)
