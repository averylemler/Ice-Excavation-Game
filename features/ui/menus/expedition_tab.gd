class_name ExpeditionTab
extends ScrollContainer
## The Pit menu's "Expedition" tab: which expedition and site this is, the
## giant find waiting in the chamber, how full the museum is, past
## expeditions, and (once the giant find is claimed) the button that starts
## the next expedition at a new site.
## READ-ONLY: reads ExpeditionService, PitService and CollectionService, and
## calls request_next_expedition.

const DONE: Color = Color(0.45, 0.9, 0.5)

var _box: VBoxContainer = VBoxContainer.new()
var _expedition: ExpeditionService = null
var _confirm: bool = false


func _ready() -> void:
	name = "Expedition"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 8)
	add_child(_box)


## Connects to the expedition service.
func bind(expedition: ExpeditionService) -> void:
	_expedition = expedition


## Rebuilds the tab. Called when the menu opens or something changes.
func refresh() -> void:
	for child: Node in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	if _expedition == null or not GameSession.is_active():
		return
	var site: ExpeditionSite = _expedition.site()
	_label("Expedition %d: %s" % [_expedition.number, site.display_name], 24)
	_label(site.blurb, 15).modulate = Color(1, 1, 1, 0.75)
	var pit: PitService = GameSession.pit
	_label(giant_line(pit), 18).modulate = DONE if pit.final_claimed else Color.WHITE
	var collection: CollectionService = GameSession.collection
	var regular: Vector2i = collection.regular_progress()
	var giants: Vector2i = collection.giant_progress()
	_label("Museum: %d of %d finds, %d of %d giant finds" % [regular.x, regular.y, giants.x, giants.y], 18)
	_label("Each pit holds about half of all finds. Finds you haven't collected yet are buried first, so the museum fills up in 2 to 3 expeditions.", 14).modulate = Color(1, 1, 1, 0.7)
	_box.add_child(HSeparator.new())
	if not pit.final_claimed:
		_label("Claim the giant find to start the next expedition. The museum, Bearville, your money and your tools come with you.", 15)
	elif not _confirm:
		var next: ExpeditionSite = _expedition.site_for(_expedition.number + 1)
		_button("Start expedition %d at %s" % [_expedition.number + 1, next.display_name], func() -> void:
			_confirm = true
			refresh())
	else:
		_label("This pit is left behind. Pick the new pit's size:", 16)
		var config: PitConfig = pit.config
		for i: int in config.sizes.size():
			if Net.is_online() and i != config.coop_size:
				continue  # co-op games are always Large (Avery)
			_button("%s: %s" % [config.sizes[i].display_name, config.sizes[i].blurb], _start.bind(i))
	if not _expedition.history.is_empty():
		_box.add_child(HSeparator.new())
		_label("Past expeditions", 18)
		for i: int in range(_expedition.history.size() - 1, -1, -1):
			var entry: Dictionary = _expedition.history[i]
			var n: int = entry.get("number", 0)
			_label("  %d. %s: claimed %s" % [n, _expedition.site_for(n).display_name,
					_name_of(StringName(str(entry.get("final", ""))))], 15)


## The line about this pit's giant find. Until it is claimed it is only a
## rumour, so the tab never names it (Avery: keep it a surprise).
static func giant_line(pit: PitService) -> String:
	if not pit.final_claimed:
		return "Rumour has it something big is buried at the bottom of this pit. Dig down and see what it is."
	var giant: String = pit.final_find.display_name if pit.final_find != null else "?"
	return "Giant find under this pit: %s (claimed)" % giant


## Called when the menu opens: drop a half-finished confirmation.
func reset() -> void:
	_confirm = false


func _start(size: int) -> void:
	_confirm = false
	_expedition.request_next_expedition(size)


func _name_of(id: StringName) -> String:
	for def: SpecimenDefinition in GameSession.pit.config.final_finds:
		if def.id == id or (id != &"" and def.replaces == id):
			return def.display_name
	return String(id) if id != &"" else "?"


func _label(text: String, font_size: int) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(l)
	return l


func _button(text: String, action: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(action)
	_box.add_child(b)
