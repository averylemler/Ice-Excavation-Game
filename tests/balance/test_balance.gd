extends TestCase
## Balance scorecard: rules and styles are usable, playthroughs repeat and
## make sense, verdict limits work. Doesn't test whether the game is balanced.

const SEED: int = 1001

static var _shared: BalanceWorld = null


func test_rules_fit_their_measures() -> void:
	var judge: BalanceJudge = BalanceJudge.new()
	var ids: Dictionary[String, bool] = {}
	var rules: Array = ResourceCatalog.load_all("res://data/balance/rules")
	check(rules.size() > 0, "there are rules")
	for rule: BalanceRule in rules:
		check(judge.measures.has(rule.measure), "%s: measure %s exists" % [rule.id, rule.measure])
		check(not ids.has(rule.id), "%s is used once" % rule.id)
		ids[rule.id] = true
		check(rule.low.size() in [1, _world().pit.layers.size()], "%s: one target, or one per layer" % rule.id)
		for list: PackedFloat32Array in [rule.high, rule.warn_low, rule.warn_high]:
			check_eq(list.size(), rule.low.size(), "%s: every limit list is as long" % rule.id)
		for i: int in rule.low.size():
			check(is_nan(rule.low[i]) or (rule.warn_low[i] <= rule.low[i] and rule.low[i] <= rule.high[i]
				and rule.high[i] <= rule.warn_high[i]), "%s: limits in order" % rule.id)


func test_verdict_limits() -> void:
	var rule: BalanceRule = BalanceRule.new()
	rule.low = [3.0]
	rule.high = [5.0]
	rule.warn_low = [1.0]
	rule.warn_high = [8.0]
	var wanted: Dictionary[float, BalanceJudge.Verdict] = {4.0: BalanceJudge.Verdict.PASS, 2.0: BalanceJudge.Verdict.WARN,
		7.0: BalanceJudge.Verdict.WARN, 0.5: BalanceJudge.Verdict.FAIL, 9.0: BalanceJudge.Verdict.FAIL}
	for value: float in wanted:
		check_eq(BalanceJudge.verdict_of(rule, 0, value), wanted[value], "verdict of %s" % value)
	check_eq(BalanceJudge.verdict_of(rule, 0, NAN), BalanceJudge.Verdict.NO_DATA, "no value, no verdict")


func test_every_style_finishes_and_repeats() -> void:
	for style: BalanceStyle in ResourceCatalog.load_all("res://data/balance/styles"):
		var run: BalanceRun = BalancePlayer.new().play(_world(), style, SEED)
		var again: BalanceRun = BalancePlayer.new().play(_world(), style, SEED)
		check(run.finished, "%s reaches the final find" % style.id)
		check_near(run.time, again.time, 0.001, "%s: same pit, same time" % style.id)
		check(run.money >= 0.0, "%s never ends in debt" % style.id)
		check_eq(run.all_finds_time >= 0.0, style.digs_finds, "%s frees every find only if it digs for them" % style.id)
		for i: int in range(1, run.layer_reached.size()):
			check(run.layer_reached[i] >= run.layer_reached[i - 1], "%s reaches layers in order" % style.id)


func test_slower_player_takes_longer() -> void:
	var style: BalanceStyle = load("res://data/balance/styles/finder.tres")
	var fast: BalanceRun = BalancePlayer.new().play(_world(), style, SEED)
	var slow: BalanceRun = BalancePlayer.new().play(_world(), style, SEED, 2.0)
	check(slow.time > fast.time * 1.5, "twice as slow takes much longer")


# Measuring the ice takes seconds: once for all tests.
func _world() -> BalanceWorld:
	if _shared == null:
		_shared = BalanceWorld.new()
		_shared.setup(tree.root)
	return _shared
