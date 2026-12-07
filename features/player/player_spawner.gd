class_name PlayerSpawner
extends MultiplayerSpawner
## Spawns one player per connected peer (host decides; clients get copies
## automatically through MultiplayerSpawner). In single-player it spawns just us.
## Must NOT wire UI; it only reports the local player via a signal.

## Emitted on each PC when ITS OWN player exists.
signal local_player_spawned(player: PlayerController)

@export var player_scene: PackedScene
## Where players appear (world space). Each new player is offset a little.
@export var spawn_point: Node3D

const SPAWN_SPACING: float = 0.8


func _ready() -> void:
	spawn_function = _spawn_player
	spawned.connect(_on_spawned)


## Starts spawning. The level calls this AFTER connecting local_player_spawned.
func start() -> void:
	if Net.is_host():
		Net.peer_joined.connect(_host_spawn)
		Net.peer_left.connect(_host_despawn)
		for peer: int in Net.get_peers():
			_host_spawn(peer)


## The local player node, or null.
func get_local_player() -> PlayerController:
	var node: Node = get_node(spawn_path).get_node_or_null(str(Net.local_peer_id()))
	return node as PlayerController


func _host_spawn(peer_id: int) -> void:
	# Connected while we were the offline host; after joining someone we are not.
	if not Net.is_host() or get_node(spawn_path).has_node(str(peer_id)):
		return
	var node: Node = spawn(peer_id)
	_on_spawned(node)


func _host_despawn(peer_id: int) -> void:
	if not Net.is_host():
		return
	var node: Node = get_node(spawn_path).get_node_or_null(str(peer_id))
	if node != null:
		node.queue_free()


## Runs on EVERY PC to build the player node for a peer.
func _spawn_player(data: Variant) -> Node:
	var peer_id: int = data
	var player: PlayerController = player_scene.instantiate() as PlayerController
	player.name = str(peer_id)
	player.set_multiplayer_authority(peer_id)
	var index: int = Net.get_peers().find(peer_id)
	player.position = spawn_point.global_position + Vector3(SPAWN_SPACING * maxi(index, 0), 0.0, 0.0)
	return player


func _on_spawned(node: Node) -> void:
	var player: PlayerController = node as PlayerController
	if player != null and player.get_multiplayer_authority() == Net.local_peer_id():
		Log.info(&"player", "Local player spawned")
		local_player_spawned.emit(player)
