class_name GuideTriggers
extends Node
## Tells GuideHints when something new turns up. Events come from the
## services' signals; a few (standing in a hole, the dark, the cold) are
## checked twice a second until their hint has been seen.
## Event names: buy:<upgrade id>, pack_full, find_seen, find_hurt, find_freed,
## hole, dark, cold, dusk, letter, deeper, fell_in, building, bear_hired.
## READ-ONLY: must NOT change game state.

const CHECK_SECONDS: float = 0.5

var _hints: GuideHints = null
var _config: GuideConfig = null
var _cold: ColdMeter = null
var _player: PlayerController = null
var _wait: float = 0.0


## Listens to the services. Call once they are all in GameSession.
func setup(hints: GuideHints, config: GuideConfig, cold: ColdMeter) -> void:
	name = "GuideTriggers"
	_hints = hints
	_config = config
	_cold = cold
	GameSession.upgrades.upgrade_purchased.connect(func(id: StringName) -> void: hints.trigger(StringName("buy:%s" % id)))
	GameSession.inventory.pack_full.connect(_on_pack_full)
	GameSession.specimen.find_discovered.connect(func(_d: SpecimenDefinition) -> void: hints.trigger(&"find_seen"))
	GameSession.specimen.condition_low.connect(func(_p: float) -> void: hints.trigger(&"find_hurt"))
	GameSession.specimen.specimen_freed.connect(
			func(_d: SpecimenDefinition, _c: float, _b: int) -> void: hints.trigger(&"find_freed"))
	GameSession.rumors.letter_delivered.connect(func(_l: RumorLetter) -> void:
		if GameSession.rumors.delivered.size() > 1:  # not the welcome letter: a new player is busy with the bear
			hints.trigger(&"letter"))
	GameSession.milestones.milestone_reached.connect(func(_i: int) -> void: hints.trigger(&"deeper"))
	GameSession.cave_ins.collapsed.connect(func(_s: Vector3) -> void: hints.trigger(&"fell_in"))
	GameSession.village.building_added.connect(func(_i: int, _g: int, loaded: bool) -> void:
		if not loaded:
			hints.trigger(&"building"))
	GameSession.workers.bears_changed.connect(func() -> void:
		if not GameSession.workers.bears.is_empty():
			hints.trigger(&"bear_hired"))
	GameSession.day_night.dusk_near.connect(func(_day: int) -> void:
		if not cold.has_jacket() and not cold.disabled:
			hints.trigger(&"dusk"))


## The local player (null while there is none).
func set_player(player: PlayerController) -> void:
	_player = player


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not is_instance_valid(_player):
		return
	_wait = CHECK_SECONDS
	var depth: float = _cold.depth()
	if depth > _config.hole_hint_depth and _hints.is_new(&"hole"):
		_hints.trigger(&"hole")
	if depth > _config.dark_hint_depth and _hints.is_new(&"dark") and not GameSession.owns(&"headlamp_1"):
		_hints.trigger(&"dark")
	if _cold.warmth < _cold.config.max_warmth * _config.cold_hint_share and _hints.is_new(&"cold"):
		_hints.trigger(&"cold")


func _on_pack_full(peer_id: int) -> void:
	# The first time, the bear and the goal card already say to sell it.
	var led: bool = GameSettings.current().next_goal and GameSession.village.toward <= 0.0 \
			and GameSession.village.buildings.is_empty()
	if peer_id == Net.local_peer_id() and not led:
		_hints.trigger(&"pack_full")
