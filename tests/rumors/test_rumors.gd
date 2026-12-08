extends TestCase
## Rumor letters (features/rumors/rumor_service.gd, data/rumors/*.tres):
## the letter data is complete, and delivering is once-only and saved.
## Runs offline, so this PC is the host.

const PIT_CONFIG: PitConfig = preload("res://data/pit/pit_config.tres")

var rumors: RumorService = null


func before_each() -> void:
	rumors = RumorService.new()
	tree.root.add_child(rumors)


func after_each() -> void:
	rumors.queue_free()
	await wait_frames(1)


func _letters() -> Array[RumorLetter]:
	var out: Array[RumorLetter] = []
	for res: Resource in ResourceCatalog.load_all(RumorService.LETTERS_DIR):
		if res is RumorLetter:
			out.append(res as RumorLetter)
	return out


func test_one_letter_per_event() -> void:
	var ids: Dictionary[StringName, bool] = {}
	var starts: int = 0
	var ends: int = 0
	var layers: Dictionary[int, int] = {}
	for letter: RumorLetter in _letters():
		check(not ids.has(letter.id), "%s id is unique" % letter.id)
		ids[letter.id] = true
		match letter.trigger:
			RumorLetter.Trigger.PIT_STARTED:
				starts += 1
			RumorLetter.Trigger.ALL_FINDS_FREED:
				ends += 1
			RumorLetter.Trigger.LAYER_REACHED:
				layers[letter.layer] = layers.get(letter.layer, 0) + 1
	check_eq(starts, 1, "one welcome letter")
	check_eq(ends, 1, "one letter when every find is freed")
	for layer: int in range(1, PIT_CONFIG.layers.size()):
		check_eq(layers.get(layer, 0), 1, "one letter for reaching layer %d" % (layer + 1))


func test_deliver_once_in_order() -> void:
	var got: Array[StringName] = []
	rumors.letter_delivered.connect(func(letter: RumorLetter) -> void: got.append(letter.id))
	check(rumors.host_deliver(&"welcome"), "welcome delivered")
	check(rumors.host_deliver(&"rumor_firn"), "firn rumor delivered")
	check(rumors.host_deliver(&"welcome"), "known id is accepted again")
	check_eq(got, [&"welcome", &"rumor_firn"] as Array[StringName], "but each letter arrives once")
	check(not rumors.host_deliver(&"no_such_letter"), "unknown id refused")


func test_snapshot_round_trip_is_quiet() -> void:
	rumors.host_deliver(&"welcome")
	rumors.deepest_layer = 2
	var data: Dictionary = rumors.get_snapshot()
	var other: RumorService = RumorService.new()
	tree.root.add_child(other)
	var messages: Array[int] = [0]
	other.letter_delivered.connect(func(_l: RumorLetter) -> void: messages[0] += 1)
	other.load_snapshot(data)
	check_eq(other.delivered.size(), 1, "letter restored")
	check_eq(other.deepest_layer, 2, "deepest layer restored")
	check_eq(messages[0], 0, "loading shows no 'new letter' message")
	other.queue_free()
