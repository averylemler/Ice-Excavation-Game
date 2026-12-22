class_name CaveIn
extends RefCounted
## One cave-in on its way, as the host counts it down (CaveInService): the
## roof creaks (WARNING), the ice falls (FALLING), then whoever it caught
## lies under the rubble for a moment (BURIED). Plain data. Must NOT change
## game state itself.

enum Phase { WARNING, FALLING, BURIED }

var phase: Phase = Phase.WARNING
## Where the roof falls (world, at the floor).
var spot: Vector3 = Vector3.ZERO
## Seconds left in this phase.
var left: float = 0.0
## Players the falling ice caught: peer id -> how (&"crushed", &"suffocated").
var trapped: Dictionary[int, StringName] = {}


func _init(p_spot: Vector3, seconds: float) -> void:
	spot = p_spot
	left = seconds


## Moves on to `next`, which lasts `seconds`.
func enter(next: Phase, seconds: float) -> void:
	phase = next
	left = seconds
