class_name CampSounds
extends Node3D
## Sounds of things that happen: money, buying, finds, letters, chests,
## milestones, sunrise and nightfall, death. Every line here is one signal and
## one sound; how a sound is made or how loud is in its SoundDefinition.
## Listens only. Must NOT change game state.

## Sound for each reason money changes; reasons not listed are silent
## (they have their own sound, or happen all the time by themselves).
const MONEY: Dictionary[StringName, StringName] = {
	&"sell": &"sell", &"lift": &"coins", &"sculpture": &"coins", &"sell_tool": &"coins",
	&"buy_upgrade": &"buy", &"hire_bear": &"buy", &"blueprint": &"coins",
}

var _stand: Node3D = null
var _full_heard: bool = false  # the pack is still full since "pack full" sounded


## Listens to the services that every dig has. `stand` is the bear's shop.
func bind(stand: Node3D, scanner: Scanner, cold_cases: ColdCaseService) -> void:
	_stand = stand
	GameSession.economy.money_changed.connect(func(_total: int, _delta: int, reason: StringName) -> void:
		if MONEY.has(reason):
			Sfx.flat(self, MONEY[reason])
		if reason == &"sell":
			Sfx.at(self, &"bear_happy", _stand.global_position + Vector3.UP * 1.5))
	GameSession.inventory.pack_full_warning.connect(_on_pack_full_warning)
	GameSession.inventory.pack_changed.connect(func(peer: int, litres: float, capacity: float) -> void:
		if peer == Net.local_peer_id() and litres < capacity - 0.001:
			_full_heard = false)
	_bind_finds(scanner, cold_cases)
	_bind_world()


## The local player died or woke up again.
func on_died(_cause: StringName, _alone: bool) -> void:
	Sfx.flat(self, &"game_over")


func _bind_finds(scanner: Scanner, cold_cases: ColdCaseService) -> void:
	GameSession.specimen.find_discovered.connect(func(_def: SpecimenDefinition) -> void: Sfx.flat(self, &"find_seen"))
	GameSession.collection.collected.connect(func(def: SpecimenDefinition, first_time: bool, loaded: bool) -> void:
		if not loaded and not def.is_final:
			Sfx.flat(self, &"find_new" if first_time else &"find_freed"))
	GameSession.pit.final_find_claimed.connect(func(_def: SpecimenDefinition, fresh: bool) -> void:
		if fresh:
			Sfx.flat(self, &"giant_find"))
	cold_cases.case_closed.connect(func(_case: ColdCaseDefinition, loaded: bool) -> void:
		if not loaded:
			Sfx.flat(self, &"case_closed"))
	scanner.scanned.connect(func(_count: int, _range: float) -> void: Sfx.flat(self, &"scan"))
	scanner.scan_refused.connect(func(_why: String) -> void: Sfx.flat(self, &"refused"))
	GameSession.caves.chest_opened.connect(func(_i: int, _upgrade: StringName, _money: int, _peer: int, fresh: bool) -> void:
		if fresh:
			Sfx.flat(self, &"chest"))


func _bind_world() -> void:
	GameSession.milestones.milestone_reached.connect(func(_i: int) -> void: Sfx.flat(self, &"milestone"))
	GameSession.rumors.letter_delivered.connect(func(_letter: RumorLetter) -> void: Sfx.flat(self, &"letter"))
	GameSession.village.building_added.connect(func(_i: int, _grade: int, loaded: bool) -> void:
		if not loaded:
			Sfx.flat(self, &"town_grows"))
	GameSession.blueprints.built.connect(func(_kind: StringName, at: Vector3) -> void: Sfx.at(self, &"build_done", at))
	GameSession.day_night.day_started.connect(func(_day: int, fresh: bool) -> void:
		if fresh:
			Sfx.flat(self, &"sunrise"))
	GameSession.day_night.night_started.connect(func(_day: int, fresh: bool) -> void:
		if fresh:
			Sfx.flat(self, &"nightfall"))


# Every PC gets this for every player (inventory's pack_full is host only).
# The pack just filled up: "pack full"; digging on with a full pack: "no".
func _on_pack_full_warning(peer: int) -> void:
	if peer == Net.local_peer_id():
		Sfx.flat(self, &"refused" if _full_heard else &"pack_full")
		_full_heard = true
