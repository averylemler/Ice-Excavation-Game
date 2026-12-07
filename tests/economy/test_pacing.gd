extends TestCase
## Economy pacing checks on the price data. (The per-level "2 to 3 upgrades
## per level" model went with the single-block levels; the pit's pacing needs
## a playtest, see DECISIONS.) Pure data, no scene.


func test_prices_climb_steeply() -> void:
	# The last tool should cost thousands of times the first (toothpick -> plasma cutter).
	var spoon: UpgradeDefinition = load("res://data/upgrades/tool_spoon.tres") as UpgradeDefinition
	var top: UpgradeDefinition = load("res://data/upgrades/tool_plasma_cutter.tres") as UpgradeDefinition
	check(top.cost >= spoon.cost * 10000, "plasma cutter costs at least 10,000x the spoon")

