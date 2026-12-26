class_name SpeedTarget
extends Resource
## The speed Frostbound should run at and on which computer, plus how long the
## speed test plays. Edit data/speed_test/speed_target.tres. Every limit is
## (pass up to here, warn up to here); past the second number is a fail.
## Must NOT measure anything; SpeedRunner does.

enum Verdict { NONE, PASS, WARN, FAIL }

## The computer the limits are meant for, in words (shown on the chart page).
@export var computer: String = ""
## True until Avery's real computer is known; the page then says so.
@export var is_placeholder: bool = true
@export_group("Limits (pass, warn)")
## Game work per frame (scripts, physics, ice), average, ms. One frame at
## 60 FPS lasts 16.7 ms, and drawing needs part of it.
@export var work_ms: Vector2 = Vector2(6.0, 10.0)
## Game work in the slowest 1 frame in 100, ms: what you feel as a stutter.
@export var stutter_ms: Vector2 = Vector2(16.7, 33.3)
## Graphics card time per frame, ms.
@export var gpu_ms: Vector2 = Vector2(12.0, 16.7)
## Milliseconds a whole frame takes, average (16.7 = 60 FPS).
@export var frame_ms: Vector2 = Vector2(16.7, 22.2)
## Draw calls per frame.
@export var draw_calls: Vector2 = Vector2(2000.0, 4000.0)
## Triangles drawn per frame.
@export var triangles: Vector2 = Vector2(2.0e6, 4.0e6)
@export_group("The test")
## Seconds each place is measured for.
@export var measure_seconds: float = 8.0
## Seconds each place runs before measuring starts.
@export var warm_up_seconds: float = 1.5
## The pit that is played (the same every time, or runs can't be compared).
@export var pit_seed: int = 1204914878
## Index into PitConfig.sizes.
@export var pit_size: int = 1


## The limits by metric name, as saved in a result file.
func limits() -> Dictionary[String, Vector2]:
	return {"work_ms": work_ms, "stutter_ms": stutter_ms, "gpu_ms": gpu_ms, "frame_ms": frame_ms,
			"draw_calls": draw_calls, "triangles": triangles}


## Pass, warn or fail for one number (NONE if the metric has no limit).
func judge(metric: String, value: float) -> Verdict:
	var all: Dictionary[String, Vector2] = limits()
	if not all.has(metric):
		return Verdict.NONE
	var limit: Vector2 = all[metric]
	if value <= limit.x:
		return Verdict.PASS
	return Verdict.WARN if value <= limit.y else Verdict.FAIL


## The worst verdict of one place's numbers.
func judge_place(numbers: Dictionary) -> Verdict:
	var worst: Verdict = Verdict.NONE
	for metric: String in numbers:
		var value: float = numbers[metric]
		worst = maxi(worst, judge(metric, value)) as Verdict
	return worst


## This target as plain data for a result file or the chart page.
func to_dict() -> Dictionary:
	var out: Dictionary = {"computer": computer, "placeholder": is_placeholder, "limits": {}}
	var all: Dictionary[String, Vector2] = limits()
	for metric: String in all:
		(out["limits"] as Dictionary)[metric] = [all[metric].x, all[metric].y]
	return out
