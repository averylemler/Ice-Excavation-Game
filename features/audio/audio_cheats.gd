class_name AudioCheats
## Console commands to hear any sound and to see what is playing.


## Adds this system's commands. `node` is where test sounds are played from.
static func register(console: CheatConsole, node: Node3D, loops: SoundLoops) -> void:
	console.register(&"sound", "sound <id>: play one sound (no id: list them)",
		func(args: PackedStringArray) -> String:
			var ids: Array[StringName] = Sfx.ids()
			if args.is_empty() or not ids.has(StringName(args[0])):
				return ", ".join(PackedStringArray(ids))
			var id: StringName = StringName(args[0])
			if Sfx.sound(id).loops:
				loops.hold("cheat", id, _in_front(node), 5.0)
			else:
				Sfx.at(node, id, _in_front(node))
			return "playing %s" % id)
	console.register(&"sound_counts", "How often each sound has played this session",
		func(_args: PackedStringArray) -> String:
			var parts: PackedStringArray = PackedStringArray()
			for id: StringName in Sfx.counts:
				parts.append("%s %d" % [id, Sfx.counts[id]])
			return ", ".join(parts))


static func _in_front(node: Node3D) -> Vector3:
	var camera: Camera3D = node.get_viewport().get_camera_3d()
	return camera.global_position - camera.global_basis.z if camera != null else Vector3.ZERO
