class_name GuideGoal
extends Resource
## One "next goal" for the player (Avery: teach the first 30 minutes). One
## .tres per goal in data/guide/goals/, in file name order; the first one
## that isn't done yet is shown. Whether it is done is read from the game's
## own state by GuideFacts, so nothing about goals is saved or sent.
## Must NOT contain logic.

enum Kind {
	MEET,  ## Walk up to `spot`.
	PACK,  ## Have `amount` pounds of ice in the pack.
	PACK_FULL,  ## Fill the pack.
	SELL,  ## Sell ice to the bear.
	UPGRADE,  ## Own upgrade `target` (or one that comes after it).
	FINDS,  ## Have freed `amount` kinds of finds, ever.
	DEPTH,  ## Dig `amount` metres deep in this pit.
	HOMES,  ## Have `amount` igloos in Bearville (bears come at 3).
	HIRE,  ## Hire a bear.
	NIGHT,  ## Be in the tent: only while a night without a jacket is near.
	GIANT,  ## Free this pit's giant find.
}

@export var kind: Kind = Kind.MEET
## Upgrade id for UPGRADE.
@export var target: StringName = &""
@export var amount: float = 0.0
## Shown before every other goal while it applies (the first night).
@export var urgent: bool = false
## The polar bear walks the player through this one.
@export var bear_leads: bool = false

@export_group("Words")
@export var title: String = ""
@export_multiline var text: String = ""
## Input action whose key is shown on the card, and what it does.
@export var action: StringName = &""
@export var action_text: String = ""
## What the bear says while it leads (lines of about 34 letters).
@export_multiline var bear_says: String = ""
## Where the arrow points: mound, stand, shop, tent, board or empty (PitSiteGuide.spot).
@export var spot: StringName = &""

@export_group("Once it can be done")
## Used instead of the words above once the goal only needs its last step
## (enough money for the upgrade, late enough to sleep). Empty = no change.
@export_multiline var ready_text: String = ""
@export var ready_action: StringName = &""
@export var ready_action_text: String = ""
@export_multiline var ready_bear_says: String = ""
@export var ready_spot: StringName = &""
