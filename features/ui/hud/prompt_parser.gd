class_name PromptParser
## Splits an interaction prompt into key + text parts so the HUD can draw the
## key as a keycap badge (Avery's UI pass): "Press E to sell" -> [E] Sell,
## "E: empty the bin   G: pick it up" -> [E] Empty the bin  [G] Pick it up,
## "Right-click: give this bear a job" -> [Right-click] Give this bear a job.
## A prompt with no key ("Empty chest") is one part with an empty key.
## Must NOT contain game logic.

const KEY_WORDS: PackedStringArray = ["Right-click", "Left click", "Tab", "Space", "Ctrl", "Shift", "Wheel"]


## The parts of `prompt`: each {"key": String, "text": String}. Empty prompt: [].
static func parse(prompt: String) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var trimmed: String = prompt.strip_edges()
	if trimmed == "":
		return parts
	var split: RegEx = RegEx.create_from_string("\\s{3,}")
	var pieces: PackedStringArray = split.sub(trimmed, "\n", true).split("\n", false)
	var press: RegEx = RegEx.create_from_string("^[Pp]ress (\\S+) to (.+)$")
	var colon: RegEx = RegEx.create_from_string("^(\\S+|Right-click|Left click):\\s*(.+)$")
	for piece: String in pieces:
		var found: RegExMatch = press.search(piece)
		if found == null:
			found = colon.search(piece)
			if found != null and not _is_key(found.get_string(1)):
				found = null
		if found == null:
			parts.append({"key": "", "text": piece})
		else:
			parts.append({"key": found.get_string(1), "text": _capital(found.get_string(2))})
	return parts


static func _is_key(word: String) -> bool:
	if word in KEY_WORDS:
		return true
	return word.length() <= 2 and word == word.to_upper() and word.strip_edges() != ""


static func _capital(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1) if text != "" else text
