extends Control
## Draws one bear's paw-step chart (footfalls.gd's result) over two strides:
## a bar while a paw is on the ground, and how far it slides while it is.
## Dev tool, drawn once and saved as a picture.

const PAPER: Color = Color.WHITE
const INK: Color = Color("1f2328")
const SOFT: Color = Color("5c6670")
const TRACK: Color = Color("eef0ee")
const BARS: Array[Color] = [Color("2b5f9e"), Color("d8772b")]
const VERDICTS: Dictionary[String, Color] = {"pass": Color("2f7d46"), "warn": Color("9a6a00"), "fail": Color("b3261e")}
const DOWN: Array[Color] = [Color("d9b8b4"), Color("cfd4cf"), Color("8fb58f")]
const LEFT: float = 170.0
const RIGHT: float = 860.0
const TOP: float = 150.0
const ROW: float = 58.0

var result: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(1180.0, 420.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, custom_minimum_size), PAPER)
	var verdict: String = result["verdict"]
	_say(Vector2(24.0, 42.0), "%s: paw steps at %.2f m/s, two strides" % [result["name"], result["speed"]], 26, INK)
	_say(Vector2(24.0, 74.0), "Stride %d mm, %.2f strides each second. A planted paw should stay still." % [
			roundi((result["stride"] as float) * 1000.0), 1.0 / (result["cycle"] as float)], 17, SOFT)
	var slide: int = roundi((result["slide"] as float) * 1000.0)
	_say(Vector2(24.0, 102.0), "%s: a planted paw slides up to %d mm while the body moves %d mm." % [
			{"pass": "Good", "warn": "So-so", "fail": "Sliding"}[verdict], slide, roundi((result["travel"] as float) * 1000.0)], 19, VERDICTS[verdict])
	_say(Vector2(LEFT, TOP - 12.0), "Bar: the paw is on the ground", 15, SOFT)
	for column: Array in [["Lands at", 890.0], ["On ground", 975.0], ["Slides", 1080.0]]:
		_say(Vector2(column[1] as float, TOP - 12.0), str(column[0]), 15, SOFT)
	var paws: Array = result["paws"]
	for p: int in paws.size():
		_paw_row(TOP + ROW * p, paws[p] as Dictionary, BARS[p % BARS.size()])
	var y: float = TOP + ROW * paws.size() + 10.0
	_down_row(y, paws)
	for i: int in 9:
		var x: float = lerpf(LEFT, RIGHT, i / 8.0)
		draw_line(Vector2(x, TOP - 4.0), Vector2(x, y + 46.0), Color(0.0, 0.0, 0.0, 0.5 if i % 4 == 0 else 0.12), 1.0)
		_say(Vector2(x - 14.0, y + 66.0), "%d%%" % ((i % 4) * 25), 14, SOFT)
	var shares: PackedStringArray = PackedStringArray()
	var down: Array = result["down"]
	for count: int in range(down.size() - 1, -1, -1):
		shares.append("%s %d%%" % [["no paw", "one paw", "both paws"][count], roundi((down[count] as float) * 100.0)])
	var fits: String = ""
	if verdict != "pass":
		var legs: float = result["leg_speed"]
		fits = " The legs don't move." if legs < 0.05 else " The legs swing back as if walking %.1f m/s." % legs
	_say(Vector2(24.0, y + 100.0), "On the ground: %s of the time.%s" % [", ".join(shares), fits], 16, INK)


func _paw_row(y: float, paw: Dictionary, color: Color) -> void:
	_say(Vector2(24.0, y + 27.0), str(paw["name"]), 18, INK)
	draw_rect(Rect2(LEFT, y, RIGHT - LEFT, 40.0), TRACK)
	for bar: Array in paw["bars"]:
		var from: float = lerpf(LEFT, RIGHT, (bar[0] as float) * 0.5)
		draw_rect(Rect2(from, y, lerpf(LEFT, RIGHT, (bar[1] as float) * 0.5) - from, 40.0), color)
	var lands: float = paw["lands"]
	_say(Vector2(890.0, y + 27.0), "never lifts" if lands < 0.0 else "%d%%" % roundi(lands * 100.0), 17 if lands >= 0.0 else 14, INK)
	_say(Vector2(975.0, y + 27.0), "%d%%" % roundi((paw["ground"] as float) * 100.0), 17, INK)
	_say(Vector2(1080.0, y + 27.0), "%d mm" % roundi((paw["slide"] as float) * 1000.0), 17, INK)


# How many paws are down at each moment.
func _down_row(y: float, paws: Array) -> void:
	_say(Vector2(24.0, y + 24.0), "Paws down", 18, INK)
	var edges: Array[float] = [0.0, 2.0]
	for paw: Dictionary in paws:
		for bar: Array in paw["bars"]:
			edges.append_array([bar[0] as float, bar[1] as float])
	edges.sort()
	for i: int in edges.size() - 1:
		if edges[i + 1] - edges[i] < 0.002:
			continue
		var middle: float = (edges[i] + edges[i + 1]) * 0.5
		var count: int = 0
		for paw: Dictionary in paws:
			for bar: Array in paw["bars"]:
				if middle > (bar[0] as float) and middle < (bar[1] as float):
					count += 1
		var from: float = lerpf(LEFT, RIGHT, edges[i] * 0.5)
		var to: float = lerpf(LEFT, RIGHT, edges[i + 1] * 0.5)
		draw_rect(Rect2(from + 1.0, y, to - from - 2.0, 34.0), DOWN[mini(count, 2)])
		if to - from > 16.0:
			_say(Vector2((from + to) * 0.5 - 5.0, y + 24.0), str(count), 15, INK)


func _say(at: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)
