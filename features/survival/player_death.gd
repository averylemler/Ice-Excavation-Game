class_name PlayerDeath
extends Node
## The local player's death (Avery: freezing on a night without a jacket,
## or ice collapsing on you, kills you and the game is over; you start again
## from the most recent save). Like warmth, death belongs to the player's own
## body: each PC keeps it for its own player and nothing is sent or saved.
## Alone, a death holds every save (SaveService.hold_saves) so the game-over
## screen can load the last one. In co-op the host's save is everyone's, so
## a dead player wakes up at camp instead (DECISIONS 2026-12-20 "Death").
## Made by the level (PitSiteSurvival), which shows the game-over screen.
## Must NOT change money, packs, ice or upgrades.

## The local player died. alone = no co-op game: the run is over and the
## last save is the way back.
signal died(cause: StringName, alone: bool)
## A dead co-op player woke up at camp.
signal revived()

## What killed you, and how to stay alive next time, per cause.
const TITLES: Dictionary[StringName, String] = {
	&"cold": "You froze to death",
	&"crushed": "You were crushed by falling ice",
	&"suffocated": "You were buried in the ice and suffocated",
}
const TIPS: Dictionary[StringName, String] = {
	&"cold": "Nights are deadly without a jacket. Sleep through them in the tent (E on the sleeping bag), or buy an Insulated Jacket.",
	&"crushed": "When the ice creaks above you, run! Support beams (B) keep deep ice roofs up.",
	&"suffocated": "When the ice creaks above you, run! Support beams (B) keep deep ice roofs up.",
}

## True from death until the level reloads (alone) or you wake up (co-op).
var dead: bool = false
## What killed you last (&"cold", &"crushed", &"suffocated", or a cheat's word).
var cause: StringName = &""
## Deaths since the level loaded (debug panel).
var deaths: int = 0


## Kills the local player (ignored while already dead).
func die(p_cause: StringName) -> void:
	if dead:
		return
	dead = true
	cause = p_cause
	deaths += 1
	var alone: bool = not Net.is_online()
	if alone:
		SaveService.hold_saves(true)
	Log.info(&"survival", "The player died (%s)%s" % [p_cause, "" if alone else " in co-op"])
	died.emit(p_cause, alone)


## Co-op: back to life (the level moves the player to camp).
func revive() -> void:
	if not dead:
		return
	dead = false
	revived.emit()


## The game-over heading for `p_cause`.
static func title_for(p_cause: StringName) -> String:
	return TITLES.get(p_cause, "You died")


## The game-over hint for `p_cause`.
static func tip_for(p_cause: StringName) -> String:
	return TIPS.get(p_cause, "")


## Lines for the debug overlay's "Survival" panel.
func debug_lines() -> PackedStringArray:
	return PackedStringArray([
		"dead %s  cause %s  deaths %d  saves held %s" % [dead, cause, deaths, SaveService.saves_held()],
	])
