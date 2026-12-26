class_name GuideCheats
## Console commands and the F3 "Guide" panel. Registered by PitSiteGuide.


## Adds this system's commands to the console.
static func register(overlay: DebugOverlay, console: CheatConsole, guide: Guide, hints: GuideHints,
		bear: GuideBear) -> void:
	overlay.register_panel("Guide", func() -> PackedStringArray:
		var lines: PackedStringArray = bear.debug_lines()
		lines.append_array(hints.debug_lines())
		lines.append_array(guide.debug_lines())
		return lines)
	console.register(&"guide_skip", "Pass over the current goal", func(_a: PackedStringArray) -> String:
		guide.skip()
		return "next goal: %s" % (guide.goal.title if guide.goal != null else "none"))
	console.register(&"guide_reset", "Bring skipped goals back and forget which hints you have seen",
		func(_a: PackedStringArray) -> String:
			guide.unskip()
			hints.clear()
			GameSettings.current().forget_hints()
			return "every hint shows again, goal: %s" % (guide.goal.title if guide.goal != null else "none"))
	console.register(&"guide_hint", "Show a hint now: guide_hint <id> (no id lists them)",
		func(args: PackedStringArray) -> String:
			if args.size() > 0 and hints.show_now(StringName(args[0])):
				return "shown"
			return "hints: " + ", ".join(hints.hints.map(func(h: GuideHint) -> String: return String(h.id))))
