class_name CoopTab
extends VBoxContainer
## The Dig menu's "Co-op" tab: host a game, join one by address, leave, and
## see who is connected. READ-ONLY: shows CoopService/Net state and calls
## CoopService.request_host/join/leave().

var _coop: CoopService = null
var _status: Label = Label.new()
var _players: Label = Label.new()
var _address: LineEdit = LineEdit.new()
var _host_button: Button = Button.new()
var _join_button: Button = Button.new()
var _leave_button: Button = Button.new()


func _ready() -> void:
	name = "Co-op"
	add_theme_constant_override("separation", 10)
	var intro: Label = Label.new()
	intro.text = "Play together on the same network (LAN). Up to 4 players.\nOne player hosts; the others join with the host's address."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(intro)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 18)
	add_child(_status)
	add_child(_players)
	_host_button.text = "Host a co-op game"
	_host_button.pressed.connect(func() -> void: _coop.request_host())
	add_child(_host_button)
	var join_row: HBoxContainer = HBoxContainer.new()
	_address.placeholder_text = "Host's address, e.g. 192.168.1.20 (127.0.0.1 = this PC)"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.text = "127.0.0.1"
	join_row.add_child(_address)
	_join_button.text = "Join"
	_join_button.pressed.connect(func() -> void: _coop.request_join(_address.text))
	join_row.add_child(_join_button)
	add_child(join_row)
	_leave_button.text = "Leave co-op game"
	_leave_button.pressed.connect(func() -> void: _coop.request_leave())
	add_child(_leave_button)


## Follows this CoopService. Called by PitMenu.bind_services().
func bind(coop: CoopService) -> void:
	_coop = coop
	coop.state_changed.connect(refresh)
	refresh()


## Re-reads the co-op state.
func refresh() -> void:
	if _coop == null:
		return
	_status.text = _coop.status
	var peers: Array[int] = Net.get_peers()
	_players.text = "Players: %d  (you are player %d%s)" % [peers.size(), Net.local_peer_id(), ", the host" if Net.is_host() else ""]
	_host_button.disabled = Net.is_online()
	_join_button.disabled = Net.is_online()
	_address.editable = not Net.is_online()
	_leave_button.disabled = not Net.is_online()
