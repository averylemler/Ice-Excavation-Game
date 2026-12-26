class_name BalanceStyle
extends Resource
## One way to play, for the balance scorecard's simulated players
## (data/balance/styles/*.tres). Must NOT know prices or contain a plan beyond
## its wants.

@export var id: StringName = &""
@export var display_name: String = ""
## One line for the scorecard page.
@export var blurb: String = ""
## Column on the scorecard, left to right.
@export var order: int = 0
## Digs out the finds it can reach. False: only mines ice, always in the
## deepest layer its tool cuts.
@export var digs_finds: bool = true
## Hires bears once Bearville sends them.
@export var hires_bears: bool = false
## Jobs handed out in this order (WorkerCrew roles: "digger", "hauler", "operator").
@export var bear_jobs: PackedStringArray = PackedStringArray()
## How much it wants each tech tree category: the next thing it saves for is
## the one with the lowest price / want. Missing or 0 = never buys there. A key
## "category:Branch" ("automation:Bears") counts before the category's own.
@export var wants: Dictionary[StringName, float] = {}


## How much this style wants upgrades of `category` on path `branch`.
func want(category: StringName, branch: String) -> float:
	return wants.get(StringName("%s:%s" % [category, branch]), wants.get(category, 0.0))
