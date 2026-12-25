class_name SpeedHistory
## Every kept speed test run (docs/speed/history.json): joins the repeats of
## one version into one run, adds it, and finds what got slower or faster than
## the run before it on the same computer. Used by tools/speed_report.gd.
## Must NOT run the test itself.

## A change is only called slower or faster past BOTH of these, and only if the
## repeats of the two versions don't overlap: two runs of the same version
## wobble (see README.md).
const NOTICE_SHARE: float = 0.25
const NOTICE_MS: float = 0.5
## Metrics that are compared.
const COMPARED: PackedStringArray = ["work_ms", "stutter_ms", "gpu_ms", "frame_ms"]
## A run whose yardstick took this much longer than is usual on that computer
## was made while the computer was busy with something else.
const BUSY_SHARE: float = 0.25


## Joins results of the same version and computer. Times: the lowest of the
## repeats (other programs can only make a run slower), with the highest kept
## in "highest". A drawing-only result from a software renderer just adds its
## counts.
static func join(results: Array[Dictionary]) -> Dictionary:
	var out: Dictionary = results[0].duplicate(true)
	out["repeats"] = 1
	var highest: Dictionary = (out["places"] as Dictionary).duplicate(true)
	out["highest"] = highest
	for i: int in range(1, results.size()):
		var other: Dictionary = results[i]
		if _is_timed(other):
			out["repeats"] = (out["repeats"] as int) + 1
			for key: String in ["new_pit_ms", "all_ice_ms", "yardstick_ms"]:
				out[key] = minf(out.get(key, INF) as float, other.get(key, INF) as float)
		var places: Dictionary = out["places"]
		var more: Dictionary = other["places"]
		for id: String in more:
			var into: Dictionary = places.get_or_add(id, {})
			var from: Dictionary = more[id]
			var high: Dictionary = highest.get_or_add(id, {})
			for metric: String in from:
				var value: float = from[metric]
				into[metric] = minf(into.get(metric, INF) as float, value)
				high[metric] = maxf(high.get(metric, value) as float, value)
	return out


## Adds a run (replacing one of the same version on the same computer).
static func add(runs: Array, run: Dictionary) -> void:
	for i: int in runs.size():
		var old: Dictionary = runs[i]
		if old["version"] == run["version"] and computer_key(old) == computer_key(run):
			runs[i] = run
			return
	runs.append(run)
	runs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["date"]) < str(b["date"]))


## Runs are only compared when this is the same.
static func computer_key(run: Dictionary) -> String:
	var c: Dictionary = run["computer"]
	return "%s | %s threads | %s | %s | %s" % [c["processor"], int(c["threads"] as float), c["graphics_card"],
			run.get("graphics", "no window"), run.get("window", "")]


## What changed from `before` to `now`: [{place, metric, before, now, slower}].
static func changes(before: Dictionary, now: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var old_places: Dictionary = before["places"]
	var places: Dictionary = now["places"]
	for id: String in places:
		if not old_places.has(id):
			continue
		var a: Dictionary = old_places[id]
		var b: Dictionary = places[id]
		for metric: String in COMPARED:
			if not a.has(metric) or not b.has(metric):
				continue
			var was: float = a[metric]
			var is_now: float = b[metric]
			if minf(_high(now, id, metric), _high(before, id, metric)) >= maxf(is_now, was):
				continue  # the repeats overlap
			if absf(is_now - was) > maxf(NOTICE_MS, was * NOTICE_SHARE):
				out.append({"place": id, "metric": metric, "before": was, "now": is_now, "slower": is_now > was})
	return out


## Fills each run's "changes" (against the run before on the same computer)
## and "busy" (the computer was slower than usual).
static func mark(runs: Array) -> void:
	var last: Dictionary[String, Dictionary] = {}
	var yardsticks: Dictionary[String, PackedFloat32Array] = {}
	for run: Dictionary in runs:
		var key: String = computer_key(run)
		var list: PackedFloat32Array = yardsticks.get(key, PackedFloat32Array())
		list.append(run.get("yardstick_ms", 0.0) as float)
		yardsticks[key] = list
	for run: Dictionary in runs:
		var key: String = computer_key(run)
		var usual: float = SpeedProbe.percentile(yardsticks[key], 0.5)
		run["busy"] = (run.get("yardstick_ms", 0.0) as float) > usual * (1.0 + BUSY_SHARE)
		run["changes"] = changes(last[key], run) if last.has(key) else []
		last[key] = run


# The highest of the repeats (the value itself if there was one run).
static func _high(run: Dictionary, id: String, metric: String) -> float:
	var highest: Dictionary = run.get("highest", run["places"])
	return (highest[id] as Dictionary)[metric]


static func _is_timed(result: Dictionary) -> bool:
	for id: String in (result["places"] as Dictionary):
		return ((result["places"] as Dictionary)[id] as Dictionary).has("work_ms")
	return false
