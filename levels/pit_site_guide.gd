class_name PitSiteGuide
extends Node
## Wires the guide into the pit level (Avery: teach the first 30 minutes):
## the next goal and its card, the polar bear that leads the first dig, the
## arrow over the goal's place, and the first-time hints and their card.
## Knows where the places goals talk about are (spot()).
## Owned by levels/pit_site.gd. Must NOT contain gameplay rules.

const CONFIG: GuideConfig = preload("res://data/guide/guide_config.tres")
## How high over each place the arrow floats (m).
const MARKER_HEIGHTS: Dictionary[StringName, float] = {&"mound": 2.3, &"stand": 4.4, &"shop": 2.6, &"tent": 2.9, &"board": 2.8}
## Room the bear leaves around the shop table and the tent (m).
const CAMP_ROOM: float = 1.9

var guide: Guide = Guide.new()
var bear: GuideBear = GuideBear.new()
var hints: GuideHints = GuideHints.new()
var triggers: GuideTriggers = GuideTriggers.new()
var marker: GoalMarker = GoalMarker.new()
var goal_card: GoalCard = GoalCard.new()
var hint_card: HintCard = HintCard.new()

var _facts: GuideFacts = null
var _places: Dictionary[StringName, Node3D] = {}
var _busy: Callable
var _player: PlayerController = null
var _greeted: bool = false


## Makes everything. `places` are the nodes at mound, stand, shop, tent and board;
## `busy` returns true while a menu or the loading screen is open. Call once
## every service is in GameSession.
func setup(places: Dictionary[StringName, Node3D], cold: ColdMeter, village: VillageView, terrain: PitTerrain,
		hud: Hud, pit_hud: PitHud, busy: Callable) -> void:
	name = "GuideSite"
	_places = places
	_busy = busy
	_facts = GuideFacts.new(CONFIG, cold, spot)
	for node: Node in [guide, bear, hints, triggers, marker]:
		add_child(node)
	guide.setup(CONFIG, _facts, busy)
	hints.setup(CONFIG, busy, _facts.has_started)
	triggers.setup(hints, CONFIG, cold)
	var obstacles: Array[Vector3] = []
	for place: StringName in [&"shop", &"tent"]:
		var at: Vector3 = places[place].global_position
		obstacles.append(Vector3(at.x, at.z, CAMP_ROOM))
	bear.setup(CONFIG, guide, village, terrain, spot, obstacles)
	goal_card.bind(guide, CONFIG)
	hint_card.bind(hints)
	pit_hud.add_card(goal_card)
	hud.add_right_card(hint_card)
	GameSession.pit.pit_started.connect(func(_seed: int, _fresh: bool) -> void:
		bear.dismiss()
		_greeted = false)


## The local player spawned.
func set_player(player: PlayerController) -> void:
	_player = player
	_facts.set_player(player)
	bear.set_player(player)
	triggers.set_player(player)


## Where a place goals talk about is (world), Vector3.INF if there is none.
func spot(place: StringName) -> Vector3:
	var node: Node3D = _places.get(place, null)
	if node == null or not is_instance_valid(node) or not node.is_inside_tree() or not node.is_visible_in_tree():
		return Vector3.INF
	return node.global_position


## Debug panel "Guide" and the guide_* cheats.
func register_debug(overlay: DebugOverlay, console: CheatConsole) -> void:
	GuideCheats.register(overlay, console, guide, hints, bear)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	# Behind the loading screen, so the bear is there when it opens, but not
	# before the pit is built and the place to dig is known.
	if not _greeted and (spot(&"mound").is_finite() or not _busy.call()):
		_greeted = true
		guide.refresh()
		if not _facts.has_started():
			bear.greet()
	if _busy.call():
		return
	var on: bool = GameSettings.current().next_goal and guide.goal != null
	var at: Vector3 = spot(guide.spot()) if on else Vector3.INF
	var to: Vector3 = at - _player.global_position
	var far: float = Vector2(to.x, to.z).length() if at.is_finite() else INF
	var ahead: Vector3 = _player.global_basis * Vector3.FORWARD
	goal_card.set_way(Vector2(ahead.x, ahead.z).angle_to(Vector2(to.x, to.z)) if is_finite(far) else 0.0, far)
	var height: float = MARKER_HEIGHTS.get(guide.spot(), 2.5)
	marker.point_at(at + Vector3.UP * height if is_finite(far) and far > CONFIG.marker_hides_within else Vector3.INF)
