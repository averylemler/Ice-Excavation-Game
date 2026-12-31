class_name DigSounds
extends Node3D
## What digging sounds like on every PC: the tool's hit on the ice, the big
## crack when loose pieces break free, the find's dull "bonk" when a tool
## hits it, power tool motors, saw strokes and the swing itself. Which hit and
## motor a tool has is in its .tres (ToolDefinition.hit_sound, motor_sound).
## Listens only. Must NOT change game state.

var _config: AudioConfig = AudioConfig.shared()
var _ice: IceService = null
var _loops: SoundLoops = null
var _players: Node = null
var _user: ToolUser = null
var _condition: float = 100.0


## Follows the services. `players` holds every player's node (named by peer id).
func bind(ice: IceService, specimens: SpecimenService, loops: SoundLoops, players: Node) -> void:
	_ice = ice
	_loops = loops
	_players = players
	ice.carve_applied.connect(_on_carved)
	specimens.focus_changed.connect(func(_i: int) -> void: _condition = INF)  # another find: don't compare
	specimens.condition_changed.connect(_on_condition_changed)
	if GameSession.saws != null:
		GameSession.saws.line_cut.connect(_on_line_cut)
	if GameSession.blocks != null:
		GameSession.blocks.block_chipped.connect(func(at: Vector3, melted: bool) -> void:
			Sfx.at(self, &"melt_drip" if melted else &"ice_hit", at))


## The local player spawned: hear their own swings at once.
func set_player(player: PlayerController) -> void:
	_user = player.tool_user
	_user.swung.connect(_on_swung)
	_user.equipped.connect(func(_t: ToolDefinition) -> void: Sfx.flat(self, &"equip"))


## Hit volume and pitch for one chip: [sound id, volume dB, pitch].
static func hit_for(tool: ToolDefinition, litres: float, config: AudioConfig) -> Array:
	var pitch: float = pow(tool.hit_pitch, config.tool_pitch_strength)
	if litres > 0.0:
		return [tool.hit_sound, 0.0, pitch]
	return [tool.hit_sound, config.too_hard_db, pitch * config.too_hard_pitch]


func _on_carved(op: CarveOp, result: IceCarveResult, by_peer: int) -> void:
	var at: Vector3 = _ice.block.to_global(op.entry_point())
	if result.loose_litres >= _config.crack_litres:
		Sfx.at(self, &"ice_crack", at)
	if by_peer == 0 or op.sweep != Vector3.ZERO:
		return  # robots and bears have their own sounds; so does a saw line
	var tool: ToolDefinition = _tool_of(by_peer)
	if tool == null:
		return
	if op.melt:
		if result.litres > 0.0:
			Sfx.at(self, &"melt_drip", at)
	elif tool.hit_sound != &"":
		var hit: Array = hit_for(tool, result.total_litres(), _config)
		Sfx.at(self, hit[0] as StringName, at, hit[1] as float, hit[2] as float)
	if by_peer != Net.local_peer_id() and tool.motor_sound != &"":
		_run_motor(str(by_peer), tool, at)


# The local player's own stroke.
func _on_swung(tool: ToolDefinition, hit: bool) -> void:
	var at: Vector3 = _user.camera.global_position - _user.camera.global_basis.z * 0.6
	if tool.motor_sound != &"":
		_run_motor("mine", tool, at)
	elif tool.motion == ToolDefinition.Motion.SAW:
		Sfx.at(self, &"saw_stroke", at)
	elif tool.motion == ToolDefinition.Motion.SWING or not hit:
		Sfx.at(self, &"swing", at)


func _run_motor(who: String, tool: ToolDefinition, at: Vector3) -> void:
	_loops.hold("motor " + who, tool.motor_sound, at, tool.swing_cooldown + _config.motor_hold, 0.0,
			pow(tool.hit_pitch, _config.tool_pitch_strength))


func _on_line_cut(points: PackedVector3Array, _block_id: int, _by_peer: int) -> void:
	if not points.is_empty():
		var middle: Vector3 = points[points.size() >> 1]
		Sfx.at(self, &"ice_break", _ice.block.to_global(middle))


func _on_condition_changed(percent: float) -> void:
	if percent < _condition - 0.01 and _condition != INF:
		Sfx.flat(self, &"find_bonk")
	_condition = percent


func _tool_of(peer: int) -> ToolDefinition:
	var player: PlayerController = _players.get_node_or_null(str(peer)) as PlayerController
	return player.tool_user.tool if player != null else null
