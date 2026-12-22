class_name WorkerDebug
## The "Bear workers" debug overlay panel's lines (F3). Read-only.

const PHASE_NAMES: PackedStringArray = ["walking to a find", "digging out a find", "running to camp",
	"waving at camp: found something!", "showing the way", "waiting by the find"]


## Lines about every bear, its job and the dig marks.
static func lines(workers: WorkerService) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray(["bears %d / %d, next hire %s, pay day in %.0f s ($%d)" % [
		workers.bears.size(), workers.config.max_bears, Format.money(workers.next_cost()), workers.day_left, workers.wage() * workers.bears.size()],
		"igloos in Bearville %d / %d needed to hire" % [workers.igloos_built(), workers.config.igloos_needed]])
	for i: int in workers.bears.size():
		var bear: Dictionary = workers.bears[i]
		var unpaid: bool = bear["unpaid"]
		var dig_y: float = bear["dig_y"]
		var pile: float = bear["pile"]
		var role: int = bear["role"]
		lines.append("#%d %s%s%s" % [i, WorkerService.ROLE_NAMES[role], " UNPAID" if unpaid else "",
			((" %.1f m deep, pile %.0f L%s%s" % [workers.terrain().surface_y() - dig_y, pile, " (marked)" if bear["marked"] else "",
				" beam" if bear["beam"] else ""]) + find_line(workers, i)) if role == WorkerService.Role.DIGGER else workers.haulers.debug_line(i)])
	lines.append(workers.marks.debug_line())
	lines.append("walk grid: %d columns read, cell %.2f m, headroom %.1f m" % [workers.paths.floors.cached_count(),
		workers.config.path_cell, workers.config.path_headroom])
	lines.append(workers.path_queue.debug_line())
	return lines


## What digger `index` is doing about a find, or "".
static func find_line(workers: WorkerService, index: int) -> String:
	var now: Dictionary = workers.diggers.job(index)
	if now.is_empty():
		return ""
	var phase: int = now["phase"]
	var walk: Dictionary = now["walk"]
	var blocked: bool = walk.get("blocked", false)
	return ", find #%d: %s%s (column %d / %d)" % [(now["find"] as int) + 1, PHASE_NAMES[phase],
		" (no way through open air yet)" if blocked else "", (now["col"] as int) + 1, (now["plan"] as Array).size()]
