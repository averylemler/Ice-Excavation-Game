class_name MeltingBlock
extends Control
## The loading screen's picture: a block of ice that melts into a puddle as
## `melt` goes from 0 to 1, with drips running off it. Drawn with shapes.
## READ-ONLY: only draws; the loading screen sets `melt`.

const ICE: Color = Color(0.72, 0.9, 1.0, 0.92)
const ICE_DARK: Color = Color(0.45, 0.72, 0.92, 0.95)
const SHINE: Color = Color(1.0, 1.0, 1.0, 0.55)
const WATER: Color = Color(0.4, 0.68, 0.95, 0.75)
const DRIP_COUNT: int = 5

## 0 = whole block, 1 = almost all puddle.
var melt: float = 0.0:
	set(value):
		melt = clampf(value, 0.0, 1.0)
		queue_redraw()

var _time: float = 0.0


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var floor_y: float = size.y * 0.86
	var block_w: float = w * lerpf(0.62, 0.5, melt)
	var block_h: float = size.y * 0.72 * lerpf(1.0, 0.12, melt)
	var left: float = (w - block_w) * 0.5
	var top: float = floor_y - block_h
	# Puddle grows under the block.
	var puddle_w: float = lerpf(block_w * 1.05, w * 0.98, melt)
	_draw_ellipse(Vector2(w * 0.5, floor_y), Vector2(puddle_w * 0.5, size.y * lerpf(0.03, 0.08, melt)), WATER)
	# Block: wobbly, slumping top edge and slightly bulging sides.
	var points: PackedVector2Array = PackedVector2Array()
	var steps: int = 16
	points.append(Vector2(left - block_w * 0.04 * melt, floor_y))
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var sag: float = sin(t * PI) * block_h * 0.12 * melt
		var wave: float = sin(t * 9.0 + _time * 2.0) * 2.5 * (0.3 + melt)
		var round_off: float = (1.0 - sin(t * PI)) * block_h * 0.08 * (0.3 + melt)
		points.append(Vector2(left + block_w * t, top + sag + wave + round_off))
	points.append(Vector2(left + block_w * (1.0 + 0.04 * melt), floor_y))
	draw_colored_polygon(points, ICE)
	# Darker lower half and a shine stripe.
	draw_rect(Rect2(left + 2.0, floor_y - block_h * 0.4, block_w - 4.0, block_h * 0.4 - 1.0), Color(ICE_DARK, 0.35))
	draw_line(Vector2(left + block_w * 0.18, top + block_h * 0.25),
			Vector2(left + block_w * 0.18, floor_y - block_h * 0.2), SHINE, maxf(block_w * 0.05, 2.0))
	draw_line(Vector2(left + block_w * 0.3, top + block_h * 0.2),
			Vector2(left + block_w * 0.3, top + block_h * 0.45), SHINE, maxf(block_w * 0.025, 1.5))
	# Drips run down the sides and fall into the puddle.
	for i: int in DRIP_COUNT:
		var phase: float = fposmod(_time * 0.7 + float(i) / float(DRIP_COUNT), 1.0)
		var x: float = left + block_w * (0.12 + 0.76 * float(i) / float(DRIP_COUNT - 1))
		var start_y: float = top + block_h * 0.3
		var y: float = lerpf(start_y, floor_y, phase * phase)
		var r: float = lerpf(2.0, 4.5, minf(phase * 2.0, 1.0))
		draw_circle(Vector2(x, y), r, Color(WATER, 0.9 * (1.0 - phase * 0.4)))


func _draw_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in 32:
		var a: float = TAU * float(i) / 32.0
		points.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(points, color)
