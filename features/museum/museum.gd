class_name Museum
extends Node3D
## The owl curator's walk-in museum (Avery: "a building that you can walk
## into", stands for every find with labels). It stands on the snow past the
## pit rim, a boardwalk away from the camp deck: small finds on tables along
## the walls, medium finds on podiums, large finds on large stands down the
## middle, and the giant final finds in their own hall at the back. Every
## stand is there from the start ("?" until found), so you can see what is
## still missing. A freed find rises out of the ice and flies to its stand.
## The owl "buys" each freed find (SpecimenService pays the bonus) and says so.
## Rebuilt when a pit of another size moves the rim.
## READ-ONLY view: listens to CollectionService, SpecimenService and
## PitService; changes no game state.

@export var config: MuseumConfig

var owl: OwlCurator = OwlCurator.new()
## Where upgrade props stand (UpgradeLooks anchors): the front of the main
## hall (door at the origin, hall toward -z) and the giant finds hall's middle.
var front_anchor: Node3D = Node3D.new()
var giant_anchor: Node3D = Node3D.new()

var _collection: CollectionService = null
var _pit_config: PitConfig = null
var _layout: MuseumLayout = null
var _exhibits: Dictionary[StringName, MuseumExhibit] = {}
var _flying: Dictionary[StringName, int] = {}
var _shell: Node3D = null
var _built_for: float = -1.0  # rim distance the building was placed for
var _idle_left: float = 0.0
var _line: int = 0
var _light: MuseumLight = MuseumLight.new()
var _stands: MuseumStands = null


func _process(delta: float) -> void:
	_idle_left -= delta
	if _idle_left <= 0.0 and owl.speaking == "" and not config.idle_lines.is_empty():
		owl.say(config.idle_lines[_line % config.idle_lines.size()], config.speech_seconds)
		_line += 1
		_idle_left = config.idle_every_seconds


## Builds the museum and follows the collection and freed finds. The level
## calls place() for every pit (the rim moves with the pit's size).
func bind(collection: CollectionService, specimens: SpecimenService, pit_config: PitConfig) -> void:
	assert(config != null, "Museum needs a MuseumConfig")
	name = "Museum"
	_collection = collection
	_pit_config = pit_config
	_layout = MuseumLayout.new(config, collection.all_definitions())
	_stands = MuseumStands.new(config)
	_light.setup(config, self)
	add_child(_light)
	collection.collected.connect(func(def: SpecimenDefinition, _first: bool, _loaded: bool) -> void:
		_refresh(def.id))
	collection.reset.connect(_refresh_all)
	specimens.specimen_freed.connect(_on_freed)
	front_anchor.name = "LooksFront"
	add_child(front_anchor)
	giant_anchor.name = "LooksGiant"
	add_child(giant_anchor)
	if GameSession.upgrades != null:
		GameSession.upgrades.stats_changed.connect(_apply_glass)
	_idle_left = config.idle_every_seconds * 0.25
	place()


## Lets the hall's light follow the sun and the time of day (either may be null).
func follow_light(sun: DirectionalLight3D, clock: DayNightService) -> void:
	_light.follow(sun, clock)


## Puts the museum past the rim of the current pit (camp centre = world
## origin, deck at the pit config's deck_height) and builds it if the rim moved.
func place() -> void:
	var dir: Vector2 = Vector2.from_angle(deg_to_rad(_pit_config.walkway_degrees))
	var rim: float = _clear_distance(dir)
	var front: float = rim + config.gap_past_rim
	position = Vector3(dir.x * front, _pit_config.deck_height, dir.y * front)
	rotation.y = atan2(-dir.x, -dir.y)  # the door (+z) faces the camp
	if is_equal_approx(rim, _built_for):
		return
	_built_for = rim
	_build(front - _deck_edge(dir))


## Where a visitor stands just inside the door (world, for the teleport cheat).
func visitor_spot() -> Vector3:
	return to_global(Vector3(0.0, 0.1, -1.2))


## A freed find leaves the ice: a copy rises, spins and flies to its stand,
## and the find itself is hidden (Specimen.take_out_of_ice).
func fly_in(find: Specimen) -> void:
	var def: SpecimenDefinition = find.definition
	var exhibit: MuseumExhibit = _exhibits.get(def.id) as MuseumExhibit
	find.take_out_of_ice()
	if exhibit == null:
		return
	_flying[def.id] = _flying_count(def.id) + 1
	var flyer: Node3D = FindModels.display_model(def, 0.0)
	flyer.top_level = true  # moves in world space, not with the museum
	add_child(flyer)
	flyer.global_transform = find.global_transform
	var top: Vector3 = flyer.global_position + Vector3.UP * config.rise_height
	var end_scale: float = FindModels.fit_scale(flyer, MuseumLayout.fit_of(config, exhibit.kind))
	var target: Vector3 = exhibit.global_position + Vector3.UP * MuseumLayout.fit_of(config, exhibit.kind) * 0.5
	var tween: Tween = flyer.create_tween()
	tween.tween_property(flyer, "global_position", top, config.rise_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(t: float) -> void:
		var mid: Vector3 = (top + target) * 0.5 + Vector3.UP * (4.0 + top.distance_to(target) * 0.15)
		flyer.global_position = top.lerp(mid, t).lerp(mid.lerp(target, t), t)  # a curved arc over the roof
		flyer.scale = Vector3.ONE * lerpf(1.0, end_scale, t)
		flyer.rotation.y = TAU * config.spin_turns * t, 0.0, 1.0, config.fly_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		flyer.queue_free()
		_flying[def.id] = _flying_count(def.id) - 1
		_refresh(def.id))


## Number of stands showing a find (tests, debug panel).
func shown_count() -> int:
	var n: int = 0
	for id: StringName in _exhibits:
		n += 1 if _exhibits[id].is_shown() else 0
	return n


## The exhibit for a kind of find (null if none; tests).
func exhibit_for(id: StringName) -> MuseumExhibit:
	return _exhibits.get(id) as MuseumExhibit


## The layout in use (tests, debug).
func layout() -> MuseumLayout:
	return _layout


## Lines for the debug overlay's museum panel.
func debug_lines() -> PackedStringArray:
	var regular: Vector2i = _collection.regular_progress()
	var giants: Vector2i = _collection.giant_progress()
	return PackedStringArray([
		"on display %d (finds %d / %d, giants %d / %d)" % [shown_count(), regular.x, regular.y, giants.x, giants.y],
		"stands: %d tables (%d finds), %d podiums, %d large, %d giant" % [_layout.tables.size(),
			_layout.count(MuseumLayout.Kind.TABLE), _layout.count(MuseumLayout.Kind.PODIUM),
			_layout.count(MuseumLayout.Kind.LARGE), _layout.count(MuseumLayout.Kind.GIANT)],
		"building %.0f m long (main hall %.0f m), %.1f m past the rim; owl says: %s" % [_layout.total_length(),
			_layout.main_length, config.gap_past_rim, owl.speaking if owl.speaking != "" else "(quiet)"]])


func _on_freed(definition: SpecimenDefinition, _condition: float, bonus: int) -> void:
	if config.buy_lines.is_empty():
		return
	var line: String = config.buy_lines[_line % config.buy_lines.size()]
	_line += 1
	owl.say(line % [definition.display_name, Format.money(bonus)], config.speech_seconds)
	_idle_left = config.idle_every_seconds


func _build(bridge_length: float) -> void:
	if _shell != null:
		remove_child(_shell)
		_shell.queue_free()
	_exhibits.clear()
	_shell = Node3D.new()
	_shell.name = "Building"
	add_child(_shell)
	_light.set_lamps(MuseumBuilding.build(_shell, config, _layout, _stands, bridge_length))
	for entry: Dictionary in _layout.exhibits:
		var exhibit: MuseumExhibit = MuseumExhibit.new()
		var def: SpecimenDefinition = entry["definition"]
		var kind: int = entry["kind"]
		exhibit.setup(config, def, kind, _stands)
		exhibit.position = entry["position"]
		exhibit.rotation.y = entry["facing"]
		_shell.add_child(exhibit)
		_exhibits[def.id] = exhibit
	if owl.get_parent() != null:
		owl.get_parent().remove_child(owl)
	owl.model = config.owl_model
	_shell.add_child(owl)
	owl.position = Vector3(config.owl_spot.x, 0.0, -config.owl_spot.y)
	# The owl faces +z; turn it to look at the door (x = 0 on the front wall,
	# z = 0), where visitors come in (Avery: it faced the wall, B-045).
	owl.rotation.y = atan2(-config.owl_spot.x, config.owl_spot.y)
	giant_anchor.position = Vector3(0.0, 0.0, -_layout.main_length - _layout.giant_length * 0.5)
	_refresh_all()
	_apply_glass()


# Glass Display Cases: every stand under glass once the team owns it (also
# for upgrades bought before cases were visible: load fires stats_changed).
func _apply_glass() -> void:
	var on: bool = GameSession.owns(config.glass_upgrade)
	for id: StringName in _exhibits:
		_exhibits[id].set_glass(on)


func _refresh_all() -> void:
	for id: StringName in _exhibits:
		_refresh(id)


func _refresh(id: StringName) -> void:
	var exhibit: MuseumExhibit = _exhibits.get(id) as MuseumExhibit
	if exhibit != null:
		exhibit.show_record(_collection.record_of(id) if _flying_count(id) <= 0 else {})


func _flying_count(id: StringName) -> int:
	return _flying[id] if _flying.has(id) else 0


# Distance from the camp centre (along `dir`) at which the museum's whole
# front, as wide as its widest hall, is outside the pit rim.
func _clear_distance(dir: Vector2) -> float:
	var pit_centre: Vector2 = PitOutline.centre(_pit_config) - _pit_config.camp_center
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var half: float = maxf(_layout.hall_width, _layout.giant_width) * 0.5 + config.wall_thickness + 0.6
	var d: float = 0.0
	while d < 300.0:
		var clear: bool = true
		for k: int in 5:
			var p: Vector2 = dir * d + side * lerpf(-half, half, k / 4.0) - pit_centre
			if p.length() <= PitOutline.radius_at(_pit_config, p.angle()):
				clear = false
				break
		if clear:
			return d
		d += 0.25
	return 0.0


# Distance from the camp centre to the deck's edge in direction `dir`.
func _deck_edge(dir: Vector2) -> float:
	var half: Vector2 = _pit_config.camp_size * 0.5
	var tx: float = half.x / absf(dir.x) if absf(dir.x) > 0.001 else INF
	var tz: float = half.y / absf(dir.y) if absf(dir.y) > 0.001 else INF
	return minf(tx, tz)
