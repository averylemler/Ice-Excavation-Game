extends TestCase
## The speed test's own sums: limits, percentiles, joining repeats, and when a
## change is called slower. (Playing the places takes minutes: that is
## tools/speed_test.sh.)


func _run(version: String, date: String, work: float, yardstick: float = 10.0, cpu: String = "A") -> Dictionary:
	return {"version": version, "date": date, "yardstick_ms": yardstick,
			"computer": {"processor": cpu, "threads": 4, "graphics_card": "none"},
			"places": {"digging": {"work_ms": work, "stutter_ms": work * 4.0}}}


func test_limits_give_pass_warn_and_fail() -> void:
	var target: SpeedTarget = SpeedTarget.new()
	target.work_ms = Vector2(6.0, 10.0)
	check_eq(target.judge("work_ms", 6.0), SpeedTarget.Verdict.PASS, "at the pass limit")
	check_eq(target.judge("work_ms", 6.1), SpeedTarget.Verdict.WARN, "between the limits")
	check_eq(target.judge("work_ms", 10.1), SpeedTarget.Verdict.FAIL, "past the warn limit")
	check_eq(target.judge("memory_mb", 1.0e9), SpeedTarget.Verdict.NONE, "no limit for it")
	check_eq(target.judge_place({"work_ms": 1.0, "gpu_ms": 99.0}), SpeedTarget.Verdict.FAIL, "a place is as good as its worst number")


func test_percentile() -> void:
	var samples: PackedFloat32Array = PackedFloat32Array([4.0, 1.0, 3.0, 2.0])
	check_eq(SpeedProbe.percentile(samples, 0.5), 2.0, "median")
	check_eq(SpeedProbe.percentile(samples, 1.0), 4.0, "worst")
	check_eq(SpeedProbe.percentile(PackedFloat32Array(), 0.5), 0.0, "nothing measured")


func test_repeats_keep_the_lowest_time_and_add_counts() -> void:
	var drawn: Dictionary = _run("v1", "2026-12-01", 0.0)
	drawn["places"] = {"digging": {"triangles": 5000.0}}
	var joined: Dictionary = SpeedHistory.join([_run("v1", "2026-12-01", 5.0), _run("v1", "2026-12-01", 4.0), drawn])
	var digging: Dictionary = (joined["places"] as Dictionary)["digging"]
	check_eq(digging["work_ms"], 4.0, "lowest of the repeats")
	check_eq(digging["triangles"], 5000.0, "counts from the drawing run")
	check_eq(joined["repeats"], 2, "the drawing run is not a repeat")


func test_only_clear_changes_on_the_same_computer_are_called_slower() -> void:
	var runs: Array = []
	SpeedHistory.add(runs, _run("v3", "2026-12-03", 6.0))
	SpeedHistory.add(runs, _run("v1", "2026-12-01", 4.0))
	SpeedHistory.add(runs, _run("v2", "2026-12-02", 4.3, 14.0))
	SpeedHistory.add(runs, _run("v2", "2026-12-02", 1.0, 10.0, "B"))
	SpeedHistory.mark(runs)
	var by: Dictionary = {}
	for run: Dictionary in runs:
		if (run["computer"] as Dictionary)["processor"] == "A":
			by[run["version"]] = run
	check_eq(((by["v2"] as Dictionary)["changes"] as Array).size(), 0, "a wobble is not a change")
	check_eq((by["v2"] as Dictionary)["busy"], true, "a slow yardstick marks the run")
	var changes: Array = (by["v3"] as Dictionary)["changes"]
	check_eq(changes.size(), 2, "work and stutter both got slower")
	check_eq((changes[0] as Dictionary)["slower"], true, "slower, not faster")


func test_overlapping_repeats_are_not_a_change() -> void:
	var before: Dictionary = SpeedHistory.join([_run("v1", "2026-12-01", 3.9), _run("v1", "2026-12-01", 5.4)])
	var now: Dictionary = SpeedHistory.join([_run("v2", "2026-12-02", 5.25), _run("v2", "2026-12-02", 5.37)])
	check_eq(SpeedHistory.changes(before, now).size(), 0, "5.25 was also seen before")
	var slow: Dictionary = SpeedHistory.join([_run("v3", "2026-12-03", 7.0), _run("v3", "2026-12-03", 8.0)])
	check_eq(SpeedHistory.changes(now, slow).size(), 2, "7 was never seen before")


func test_measuring_a_version_again_replaces_it() -> void:
	var runs: Array = []
	SpeedHistory.add(runs, _run("v1", "2026-12-01", 4.0))
	SpeedHistory.add(runs, _run("v1", "2026-12-01", 5.0))
	check_eq(runs.size(), 1, "one entry per version and computer")


func test_the_target_file_loads_and_every_place_exists() -> void:
	var target: SpeedTarget = load(SpeedRunner.TARGET_PATH) as SpeedTarget
	check(target != null and target.computer != "", "the target names a computer")
	for place: Array in SpeedRunner.PLACES:
		var script: GDScript = load(place[2] as String) as GDScript
		check(script != null and script.can_instantiate(), "%s loads" % place[0])
