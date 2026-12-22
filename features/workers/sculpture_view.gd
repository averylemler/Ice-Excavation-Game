class_name SculptureView
extends Node3D
## Shows the bear artist's sculptures from WorkerArtist: the block being
## carved beside it, finished ones waiting behind the Ice Polisher (E opens
## the sell-or-put-up box) and the ones along the street in Bearville.
## Read-only. Must NOT change game state.

## The player pressed E on waiting sculpture `id`.
signal sculpture_used(id: int)

var _artist: WorkerArtist = null
var _pit: PitService = null
var _nodes: Dictionary[int, Node3D] = {}  # sculpture id -> its body
var _block: MeshInstance3D = null


## Follows `artist`; the town moves with the size of `pit`. Called once by the level.
func bind(artist: WorkerArtist, pit: PitService) -> void:
	_artist = artist
	_pit = pit
	_block = AutomationModels.ice_cube(0.9)
	_block.material_override = AutomationModels.material("clear")
	_block.visible = false
	add_child(_block)
	artist.sculptures_changed.connect(_refresh)
	_refresh()


## The body of sculpture `id` (tests, screenshots), or null.
func body(id: int) -> Node3D:
	return _nodes.get(id)


func _refresh() -> void:
	for node: Node3D in _nodes.values():
		node.queue_free()
	_nodes.clear()
	_block.visible = not _artist.carving.is_empty() and _artist.stand_world() != Vector3.INF
	if _block.visible:
		_block.global_position = _artist.block_world() + Vector3.UP * 0.45
	var village: VillageConfig = GameSession.village.config if GameSession.village != null else null
	var layout: VillageLayout = VillageLayout.new(village, _pit.config) if village != null and _artist.in_town() > 0 else null
	for s: Dictionary in _artist.sculptures:
		var id: int = s["id"]
		var spot: int = s["town"]
		if spot != WorkerArtist.NOT_IN_TOWN and layout == null:
			continue
		var node: Interactable = _make(s)
		_nodes[id] = node
		if spot == WorkerArtist.NOT_IN_TOWN:
			node.global_position = s["pos"]
			node.look_at(node.global_position + (node.global_position - _artist.stand_world()) * Vector3(1, 0, 1), Vector3.UP)
			node.prompt = "E: sell this sculpture or put it up in Bearville"
			node.interacted.connect(sculpture_used.emit.bind(id))
			AutomationModels.sign(node, Vector3(0.0, 2.6, 0.0)).text = "%s\n%s" % [SculptureModels.name_of(id).to_upper(), Format.money(_artist.price_of(id))]
		else:
			node.global_transform = layout.street_spot(spot)
			node.prompt = "%s, carved from %s" % [SculptureModels.name_of(id), IceLoad.layer_name(s["layer"] as int)]


func _make(s: Dictionary) -> Interactable:
	var node: Interactable = Interactable.new()
	node.name = "Sculpture%d" % s["id"]
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.1, 2.0, 1.1)
	shape.shape = box
	shape.position = Vector3(0.0, 1.0, 0.0)
	node.add_child(shape)
	var tint: Color = GameSession.village.grade_color(s["layer"] as int) if GameSession.village != null else Color.WHITE
	node.add_child(SculptureModels.build(s["id"] as int, tint))
	add_child(node)
	return node
