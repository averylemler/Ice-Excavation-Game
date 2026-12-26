class_name GuideHints
extends Node
## Shows a hint the first time each new thing turns up: queues the
## GuideHints whose trigger fires, one on screen at a time, and remembers
## the ones this player has seen (GameSettings.seen_hints, on this PC).
## Waits while a menu is open. HintCard draws them.
## READ-ONLY: must NOT change game state.

## Show this hint, or hide the card (null).
signal hint_changed(hint: GuideHint)

const HINT_DIR: String = "res://data/guide/hints/"

var hints: Array[GuideHint] = []
var current: GuideHint = null

var _config: GuideConfig = null
var _busy: Callable
var _started: Callable
var _queue: Array[GuideHint] = []
var _left: float = 0.0
var _gap: float = 0.0


## `busy` returns true while a menu or the loading screen covers the game,
## `started` once the player has dug: until then only the bear talks.
func setup(config: GuideConfig, busy: Callable, started: Callable) -> void:
	name = "GuideHints"
	_config = config
	_busy = busy
	_started = started
	for res: Resource in ResourceCatalog.load_all(HINT_DIR):
		hints.append(res as GuideHint)


## Something happened: queues its hint unless this player has seen it.
func trigger(event: StringName) -> void:
	if not GameSettings.current().first_hints:
		return
	for hint: GuideHint in hints:
		if not hint.triggers.has(event) or hint == current or _queue.has(hint) \
				or GameSettings.current().has_seen_hint(hint.id):
			continue
		if hint.urgent:
			_queue.push_front(hint)
			if current != null and not current.urgent:  # danger doesn't wait for a tip to finish
				_show(null)
				_gap = 0.0
		else:
			_queue.append(hint)


## True if this hint could still be shown (checks that cost something can stop).
func is_new(id: StringName) -> bool:
	return GameSettings.current().first_hints and not GameSettings.current().has_seen_hint(id)


## Shows a hint now, seen or not (cheat `guide_hint`). False if there is none.
func show_now(id: StringName) -> bool:
	for hint: GuideHint in hints:
		if hint.id == id:
			_show(hint)
			return true
	return false


## Drops everything that is waiting and hides the card.
func clear() -> void:
	_queue.clear()
	_show(null)


## Lines for the "Guide" debug panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray(["hint: %s (%.1f s left), %d waiting, %d of %d seen" % [
			current.id if current != null else &"none", maxf(_left, 0.0), _queue.size(),
			GameSettings.current().seen_hints.size(), hints.size()]])


func _process(delta: float) -> void:
	if _config == null or _busy.call():
		return
	if not GameSettings.current().first_hints:
		if current != null or not _queue.is_empty():
			clear()
		return
	if current != null:
		_left -= delta
		if _left <= 0.0:
			_show(null)
			_gap = _config.hint_gap
		return
	_gap -= delta
	if _gap <= 0.0 and not _queue.is_empty() and (_queue[0].urgent or _started.call()):
		_show(_queue.pop_front() as GuideHint)


func _show(hint: GuideHint) -> void:
	current = hint
	if hint != null:
		_left = _config.hint_seconds + hint.text.length() * _config.hint_seconds_per_letter
		GameSettings.current().mark_hint_seen(hint.id)
	hint_changed.emit(hint)
