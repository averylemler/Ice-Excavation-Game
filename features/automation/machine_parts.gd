extends RefCounted
## Parts the yard's machines share: hatches a belt plugs into, warning
## stripes, bolts, gauges and feet. Used by the *_models.gd scripts beside
## it. Looks only.

const PORT: Vector2 = Vector2(0.72, 0.42)


## Hatches with rubber strips for the belts, at belt height, on the `sides`
## (0 front +z, 1 right +x, 2 back, 3 left) of a machine `half` m deep.
static func ports(f: MeshForge, half: float, sides: Array[int] = [0, 1, 2, 3]) -> void:
	for side: int in sides:
		f.at(Vector3.ZERO, Vector3(0.0, side * 90.0, 0.0))
		f.paint(&"iron").box(Vector3(PORT.x, PORT.y, 0.03), Vector3(0.0, 0.52, half), 0.0)
		f.paint(&"dark_steel")
		for x: float in [-1.0, 1.0]:
			f.box(Vector3(0.06, PORT.y + 0.1, 0.09), Vector3(x * PORT.x * 0.5, 0.52, half + 0.015), 0.012)
		for y: float in [-1.0, 1.0]:
			f.box(Vector3(PORT.x + 0.06, 0.06, 0.09), Vector3(0.0, 0.52 + y * PORT.y * 0.5, half + 0.015), 0.012)
		f.paint(&"rubber")
		for i: int in 6:
			f.box(Vector3(0.092, 0.27, 0.012), Vector3((i - 2.5) * 0.1, 0.575, half + 0.028 + (i % 2) * 0.012), 0.003, Vector3(5.0 - i % 3 * 3.0, 0.0, 0.0))
	f.at()


## A yellow and black warning strip `length` long, facing `turned` degrees.
static func stripes(f: MeshForge, length: float, height: float, pos: Vector3, turned: float) -> void:
	f.at(pos, Vector3(0.0, turned, 0.0))
	f.paint(&"yellow").box(Vector3(length, height, 0.012), Vector3.ZERO, 0.002)
	f.paint(&"plastic")
	var count: int = roundi(length / (height * 1.7))
	var step: float = length / count
	for i: int in count:
		var x: float = -length * 0.5 + step * i
		f.plate(PackedVector2Array([Vector2(x, -height * 0.5), Vector2(x + step * 0.5, -height * 0.5), Vector2(x + step, height * 0.5),
				Vector2(x + step * 0.5, height * 0.5)]), 0.015)
	f.at()


## Hexagon bolt heads at each of `spots`, facing `degrees` from straight up.
static func bolts(f: MeshForge, spots: PackedVector3Array, r: float, degrees: Vector3) -> void:
	for spot: Vector3 in spots:
		f.drum(r, r * 0.9, r * 0.8, spot, degrees, 6)


## A round dial facing +z.
static func gauge(f: MeshForge, r: float, pos: Vector3) -> void:
	f.paint(&"brass").drum(r, r, r * 0.5, pos, Vector3(90.0, 0.0, 0.0), 18)
	f.paint(&"dial").drum(r * 0.82, r * 0.82, 0.004, pos + Vector3(0.0, 0.0, r * 0.5), Vector3(90.0, 0.0, 0.0), 18, 0.0)
	f.paint(&"red").box(Vector3(r * 0.1, r * 0.75, 0.004), pos + Vector3(r * 0.2, r * 0.18, r * 0.5 + 0.006), 0.0, Vector3(0.0, 0.0, -45.0))


## A leg from `foot` to `top` with a flat plate to stand on.
static func leg(f: MeshForge, foot: Vector3, top: Vector3, r: float, finish: StringName) -> void:
	f.paint(finish).rod(foot, top, r, -1.0, 8)
	f.paint(&"iron").box(Vector3(r * 4.4, 0.035, r * 4.4), foot + Vector3(0.0, 0.018, 0.0), 0.008)
