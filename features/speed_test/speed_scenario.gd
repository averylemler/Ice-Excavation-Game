class_name SpeedScenario
extends RefCounted
## One place the speed test plays: sets it up in the pit, then does the
## same thing on the same physics step every run. One file per place in
## scenarios/ (listed in SpeedRunner.PLACES). Must NOT measure anything.

var rig: SpeedRig = null


## Digs, builds or walks to the place. Not measured.
func set_up() -> void:
	pass


## One physics step (60 a second) while warming up and measuring.
func step(_index: int) -> void:
	pass


## Lets go of keys and undoes anything global.
func tear_down() -> void:
	pass
