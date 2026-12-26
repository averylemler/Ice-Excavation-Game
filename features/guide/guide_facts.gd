class_name GuideFacts
extends RefCounted
## Reads the game's own state to tell how far along a GuideGoal is. Because
## goals are measured and not remembered, an old save starts at the right
## goal and co-op friends see the same one.
## READ-ONLY: must NOT change game state.

var _config: GuideConfig = null
var _cold: ColdMeter = null
var _spot: Callable  # (StringName) -> Vector3, Vector3.INF if there is none
var _player: PlayerController = null
var _met: bool = false


## `cold` knows if the night is safe; `spot` gives a place by name.
func _init(config: GuideConfig, cold: ColdMeter, spot: Callable) -> void:
	_config = config
	_cold = cold
	_spot = spot


## The local player.
func set_player(player: PlayerController) -> void:
	_player = player


## Ice was dug or sold, or a find freed: this isn't a brand new game.
func has_started() -> bool:
	return _sold() or GameSession.specimen.freed_count() > 0 or GameSession.collection.found_count() > 0 \
			or _pack() >= 1.0


## True if `goal` is behind the player (or, if urgent, doesn't apply now).
func is_done(goal: GuideGoal) -> bool:
	match goal.kind:
		GuideGoal.Kind.MEET:
			_met = _met or has_started() or _is_near(goal.spot)
			return _met
		GuideGoal.Kind.PACK, GuideGoal.Kind.PACK_FULL:
			return _sold() or value(goal) >= goal_value(goal) - 0.01
		GuideGoal.Kind.SELL:
			return _sold()
		GuideGoal.Kind.UPGRADE:
			return _owns_or_later(goal.target)
		GuideGoal.Kind.HIRE:
			return not GameSession.workers.bears.is_empty()
		GuideGoal.Kind.NIGHT:
			return not _night_near()
		GuideGoal.Kind.GIANT:
			return GameSession.pit.final_claimed
		_:
			return value(goal) >= goal_value(goal)


## Only the last step is left (enough money, late enough to sleep).
func is_ready(goal: GuideGoal) -> bool:
	match goal.kind:
		GuideGoal.Kind.UPGRADE, GuideGoal.Kind.HIRE:
			return value(goal) >= goal_value(goal)
		GuideGoal.Kind.NIGHT:
			return GameSession.sleep != null and GameSession.sleep.can_sleep()
		_:
			return false


## How far along the goal is, in its own unit (litres, dollars, finds, metres).
func value(goal: GuideGoal) -> float:
	match goal.kind:
		GuideGoal.Kind.PACK, GuideGoal.Kind.PACK_FULL:
			return _pack()
		GuideGoal.Kind.UPGRADE:
			return GameSession.economy.get_money()
		GuideGoal.Kind.HIRE:
			return GameSession.economy.get_money() if GameSession.workers.hire_unlocked() else 0
		GuideGoal.Kind.FINDS:
			return GameSession.collection.found_count()
		GuideGoal.Kind.DEPTH:
			return GameSession.milestones.depth_reached()
		GuideGoal.Kind.HOMES:
			return GameSession.workers.igloos_built()
	return 0.0


## What value() has to reach.
func goal_value(goal: GuideGoal) -> float:
	match goal.kind:
		GuideGoal.Kind.PACK:
			return minf(IceWeight.litres_from_lbs(goal.amount), GameSession.inventory.get_capacity())
		GuideGoal.Kind.PACK_FULL:
			return GameSession.inventory.get_capacity()
		GuideGoal.Kind.UPGRADE:
			var def: UpgradeDefinition = GameSession.upgrades.get_definition(goal.target)
			return def.cost if def != null else 0
		GuideGoal.Kind.HIRE:
			return GameSession.workers.next_cost()
	return goal.amount


## "$12 / $35", "10 / 121 lbs", "1.2 / 3.1 m", or "" for goals without a count.
func progress_text(goal: GuideGoal) -> String:
	var now: float = value(goal)
	var need: float = goal_value(goal)
	match goal.kind:
		GuideGoal.Kind.PACK, GuideGoal.Kind.PACK_FULL:
			return IceWeight.of(now, need)
		GuideGoal.Kind.UPGRADE, GuideGoal.Kind.HIRE:
			return "%s / %s" % [Format.money(int(now)), Format.money(int(need))]
		GuideGoal.Kind.FINDS, GuideGoal.Kind.HOMES:
			return "%d / %d" % [int(now), int(need)]
		GuideGoal.Kind.DEPTH:
			return "%.1f / %.1f m" % [now, need]
	return ""


func _pack() -> float:
	return GameSession.inventory.get_litres(Net.local_peer_id())


func _sold() -> bool:
	var village: VillageService = GameSession.village
	return village.toward > 0.0 or not village.buildings.is_empty()


func _is_near(spot: StringName) -> bool:
	var at: Vector3 = _spot.call(spot)
	return is_instance_valid(_player) and at.is_finite() and _player.global_position.distance_to(at) <= _config.near


func _night_near() -> bool:
	var clock: DayNightService = GameSession.day_night
	if clock == null or _cold.disabled or _cold.has_jacket():
		return false
	return clock.is_night() or clock.seconds_to_change() <= _config.night_warning_seconds


# Owned, or something further along its line is: a Spoon sold back at the
# tool rack doesn't bring its goal back.
func _owns_or_later(id: StringName) -> bool:
	var upgrades: UpgradeService = GameSession.upgrades
	for def: UpgradeDefinition in upgrades.get_all_definitions():
		if not upgrades.is_owned(def.id):
			continue
		var step: UpgradeDefinition = def
		while step != null:
			if step.id == id:
				return true
			step = upgrades.get_definition(step.requires) if step.requires != &"" else null
	return false
