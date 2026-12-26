extends RefCounted
## The fur in the trader's picture, for build_trader_rig.gd: finds a piece of
## plain fur for new skin, and paints the brown that was hidden behind the arms.
## Dev tool.

var colors: Image = null
var _tone: Color = Color.WHITE  # light fur
var _clean: Rect2  # the largest square of plain fur (shares of the picture)


## Reads the model's colour picture (a copy of it).
func _init(picture: Image) -> void:
	colors = picture
	if colors.is_compressed():
		colors.decompress()
	colors.clear_mipmaps()
	colors.convert(Image.FORMAT_RGB8)
	_clean = _plain_fur()
	_tone = colors.get_pixelv(Vector2i(_clean.get_center() * Vector2(colors.get_size())))


## Paints the brown in the picture of a triangle light, by `share` (0..1) at
## each corner; `uvs`: where the picture shows its corners.
func paint(uvs: Array[Vector2], share: Array[float]) -> void:
	var size: Vector2 = Vector2(colors.get_size())
	var a: Vector2 = uvs[0] * size
	var b: Vector2 = uvs[1] * size
	var c: Vector2 = uvs[2] * size
	var area: float = (b - a).cross(c - a)
	if absf(area) < 0.001:
		return
	for y: int in range(floori(minf(a.y, minf(b.y, c.y))) - 1, ceili(maxf(a.y, maxf(b.y, c.y))) + 2):
		for x: int in range(floori(minf(a.x, minf(b.x, c.x))) - 1, ceili(maxf(a.x, maxf(b.x, c.x))) + 2):
			var p: Vector2 = Vector2(x + 0.5, y + 0.5)
			var v: float = (p - a).cross(c - a) / area
			var w: float = (b - a).cross(p - a) / area
			var margin: float = 1.5 * a.distance_to(b) / absf(area)  # a little past the edge, against seams
			if v < -margin or w < -margin or v + w > 1.0 + margin or x < 0 or y < 0 or x >= size.x or y >= size.y:
				continue
			var old: Color = colors.get_pixel(x, y)
			var brown: float = smoothstep(0.66, 0.42, old.v - old.s * 0.7) * clampf(share[0] * (1.0 - v - w) + share[1] * v + share[2] * w, 0.0, 1.0)
			colors.set_pixel(x, y, old.lerp(_tone * (0.86 + 0.14 * old.v), brown))


## Where a triangle of new fur finds its picture: seen from the side, laid over
## the piece of plain fur.
func place(corners: Array[Vector3]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Vector3 in corners:
		out.append(spot(Vector2(clampf(inverse_lerp(-0.4, 0.55, c.z), 0.0, 1.0), clampf(inverse_lerp(1.5, 0.55, c.y), 0.0, 1.0))))
	return out


## Whether the picture is dark in the middle of a triangle: skin that was
## hidden, or a shadow painted on it.
func is_dark(uvs: Array[Vector2]) -> bool:
	var at: Vector2i = Vector2i((uvs[0] + uvs[1] + uvs[2]) / 3.0 * Vector2(colors.get_size()))
	return not _is_fur(colors.get_pixelv(at.clamp(Vector2i.ZERO, colors.get_size() - Vector2i.ONE)), 0.5)


## Where the picture shows `share` (0..1 each way) of the piece of plain fur.
func spot(share: Vector2) -> Vector2:
	return _clean.position + _clean.size * share


# The largest square in the picture that is all light fur (share of the picture).
func _plain_fur() -> Rect2:
	const GRID: int = 256
	var sizes: PackedInt32Array = PackedInt32Array()  # side of the largest square that ends at each cell
	sizes.resize(GRID * GRID)
	var best: int = 0
	var step: int = colors.get_width() / GRID
	for y: int in range(1, GRID):
		for x: int in range(1, GRID):
			var good: bool = true
			for k: int in 4:
				good = good and _is_fur(colors.get_pixel(x * step + (k % 2) * step / 2, y * step + (k / 2) * step / 2), 0.55)
			var i: int = y * GRID + x
			sizes[i] = 1 + mini(sizes[i - 1], mini(sizes[i - GRID], sizes[i - GRID - 1])) if good else 0
			best = i if sizes[i] > sizes[best] else best
	var side: float = sizes[best] - 2.0
	print("plain fur: %d of %d" % [side, GRID])
	return Rect2(Vector2(best % GRID - side, best / GRID - side) / GRID, Vector2.ONE * side / GRID)


func _is_fur(c: Color, light: float) -> bool:
	return c.v - c.s * 0.7 > light
