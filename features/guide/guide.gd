class_name Guide
extends Node
## Picks the player's next goal: the first GuideGoal in data/guide/goals/
## that isn't done, or an urgent one that applies now (the first night).
## GoalCard shows it, GoalMarker points at its spot and GuideBear leads the
## first ones. Each PC works it out from the shared game state (GuideFacts).
## READ-ONLY: must NOT change game state.

## The goal, its words or its progress changed.
signal changed()
## A goal was just finished (not sent for goals a save had already done).
signal goal_done(goal: GuideGoal)

const GOAL_DIR: String = "res://data/guide/goals/"

var goals: Array[GuideGoal] = []
var facts: GuideFacts = null
## The next goal, or null when every goal is done (or before the pit is ready).
var goal: GuideGoal = null
## Only the goal's last step is left (GuideFacts.is_ready).
var ready_now: bool = false

var _config: GuideConfig = null
var _busy: Callable
var _wait: float = 0.0
var _skipped: Dictionary[GuideGoal, bool] = {}
var _progress: String = ""


## `busy` returns true while a menu or the loading screen covers the game.
func setup(config: GuideConfig, p_facts: GuideFacts, busy: Callable) -> void:
	name = "Guide"
	_config = config
	facts = p_facts
	_busy = busy
	for res: Resource in ResourceCatalog.load_all(GOAL_DIR):
		goals.append(res as GuideGoal)


## True while a menu or the loading screen covers the game.
func is_busy() -> bool:
	return _busy.call()


## Works the goal out again now.
func refresh() -> void:
	if not GameSession.is_active():
		return
	var before: GuideGoal = goal
	var was_ready: bool = ready_now
	var was: String = _progress
	goal = _next()
	ready_now = goal != null and facts.is_ready(goal)
	_progress = facts.progress_text(goal) if goal != null else ""
	if before != null and before != goal and not before.urgent and not _skipped.has(before) and facts.is_done(before):
		goal_done.emit(before)
	if before != goal or was_ready != ready_now or was != _progress:
		changed.emit()


## The goal's words now.
func text() -> String:
	return goal.ready_text if ready_now and goal.ready_text != "" else goal.text


## Input action to show with the goal, and what it does ("" = none).
func action() -> StringName:
	return goal.ready_action if ready_now and goal.ready_action != &"" else goal.action


func action_text() -> String:
	return goal.ready_action_text if ready_now and goal.ready_action != &"" else goal.action_text


## What the bear says about the goal ("" = nothing).
func bear_says() -> String:
	if goal == null or not goal.bear_leads:
		return ""
	return goal.ready_bear_says if ready_now and goal.ready_bear_says != "" else goal.bear_says


## Name of the place the goal is at (&"" = anywhere).
func spot() -> StringName:
	if goal == null:
		return &""
	return goal.ready_spot if ready_now and goal.ready_spot != &"" else goal.spot


## "$12 / $35" and so on, "" for goals without a count.
func progress_text() -> String:
	return _progress


## Progress as a share (0..1).
func progress_share() -> float:
	return clampf(facts.value(goal) / maxf(facts.goal_value(goal), 0.001), 0.0, 1.0) if goal != null else 0.0


## Passes over the current goal on this PC (cheat `guide_skip`).
func skip() -> void:
	if goal != null:
		_skipped[goal] = true
		refresh()


## Brings skipped goals back (cheat `guide_reset`).
func unskip() -> void:
	_skipped.clear()
	refresh()


## Lines for the "Guide" debug panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = ["goal: %s %s%s" % [goal.title if goal != null else "none", _progress,
			"  (ready)" if ready_now else ""]]
	for g: GuideGoal in goals:
		var state: String = "skipped" if _skipped.has(g) else ("done" if facts.is_done(g) else "to do")
		lines.append("%s: %s" % [state, g.title])
	return lines


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or facts == null or _busy.call():
		return
	_wait = _config.refresh_seconds
	refresh()


func _next() -> GuideGoal:
	for g: GuideGoal in goals:
		if g.urgent and not _skipped.has(g) and not facts.is_done(g):
			return g
	for g: GuideGoal in goals:
		if not g.urgent and not _skipped.has(g) and not facts.is_done(g):
			return g
	return null
