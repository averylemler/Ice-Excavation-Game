extends SceneTree
## Plays Frostbound with simulated players and writes the balance scorecard:
## docs/balance/history.json (one entry per run) and docs/balance/scorecard.html.
## Run: tools/balance_scorecard.sh   (about a minute)
## Only starts tools/balance/scorecard_steps.gd, because autoload names
## (Log, Net) don't exist yet while a -s script compiles.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var steps: RefCounted = (load("res://tools/balance/scorecard_steps.gd") as GDScript).new() as RefCounted
	var code: int = steps.call("run", self)
	quit(code)
