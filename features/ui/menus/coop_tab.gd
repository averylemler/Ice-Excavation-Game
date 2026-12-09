class_name CoopTab
extends VBoxContainer
## The Pit menu's "Co-op" tab: host over Steam and invite friends, join a
## friend who is playing, or host/join on the local network (LAN). READ-ONLY:
## shows CoopService/Net state and calls CoopService.request_*().

var _coop: CoopService = null
var _status: Label = Label.new()
var _players: Label = Label.new()
var _steam_state: Label = Label.new()
var _steam_host_button: Button = Button.new()
var _invite_button: Button = Button.new()
var _friends_box: VBoxContainer = VBoxContainer.new()
var _address: LineEdit = LineEdit.new()
var _host_button: Button = Button.new()
var _join_button: Button = Button.new()
var _leave_button: Button = Button.new()
var _version: Label = Label.new()


func _ready() -> void:
	name = "Co-op"
	add_theme_constant_override("separation", 8)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 18)
	add_child(_status)
	add_child(_players)
	_leave_button.text = "Leave co-op game"
	_leave_button.pressed.connect(func() -> void: _coop.request_leave())
	add_child(_leave_button)
	_build_steam_section()
	_build_lan_section()


## Follows this CoopService. Called by PitMenu.bind_services().
func bind(coop: CoopService) -> void:
	_coop = coop
	coop.state_changed.connect(refresh)
	refresh()


## Re-reads the co-op state.
func refresh() -> void:
	if _coop == null:
		return
	var online: bool = Net.is_online()
	var steam_ok: bool = Net.steam.is_available()
	_status.text = _coop.status
	var peers: Array[int] = Net.get_peers()
	_players.text = "Players: %d  (you are player %d%s)" % [peers.size(), Net.local_peer_id(), ", the host" if Net.is_host() else ""]
	var members: PackedStringArray = Net.steam.get_member_names()
	if not members.is_empty():
		_players.text += "\nIn the lobby: %s" % ", ".join(members)
	_steam_state.text = ("Signed in as %s." % Net.steam.get_my_name()) if steam_ok \
		else "Steam is not available: %s." % Net.steam.unavailable_reason
	# Co-op games are always the Large pit (Avery): host from a Large pit.
	var pit: PitService = GameSession.pit  # null before a game starts
	var wrong_size: bool = pit != null and pit.size != pit.config.coop_size
	if wrong_size and not online:
		_status.text += "\nCo-op games use a %s pit. To host, start one first: Pit tab > Start a new pit > %s." % [
				pit.config.sizes[pit.config.coop_size].display_name, pit.config.sizes[pit.config.coop_size].display_name]
	_steam_host_button.disabled = online or not steam_ok or wrong_size
	_invite_button.disabled = not (steam_ok and Net.steam.lobby_id != 0 and Net.is_host())
	_host_button.disabled = online or wrong_size
	_join_button.disabled = online
	_address.editable = not online
	_leave_button.disabled = not online
	_version.text = "Game version code: %s (must match your friend's)" % CoopService.content_fingerprint()
	_refresh_friends(steam_ok and not online)


func _build_steam_section() -> void:
	add_child(HSeparator.new())
	add_child(_heading("Play with Steam friends (over the internet)"))
	_steam_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_steam_state)
	var row: HBoxContainer = HBoxContainer.new()
	_steam_host_button.text = "Host on Steam"
	_steam_host_button.pressed.connect(func() -> void: _coop.request_host_steam())
	row.add_child(_steam_host_button)
	_invite_button.text = "Invite friends"
	_invite_button.pressed.connect(func() -> void: _coop.request_invite())
	row.add_child(_invite_button)
	var refresh_button: Button = Button.new()
	refresh_button.text = "Refresh friends"
	refresh_button.pressed.connect(refresh)
	row.add_child(refresh_button)
	add_child(row)
	add_child(_friends_box)


func _build_lan_section() -> void:
	add_child(HSeparator.new())
	add_child(_heading("Same network (LAN)"))
	_host_button.text = "Host on LAN"
	_host_button.pressed.connect(func() -> void: _coop.request_host())
	var join_row: HBoxContainer = HBoxContainer.new()
	join_row.add_child(_host_button)
	_address.placeholder_text = "Host's address, e.g. 192.168.1.20 (127.0.0.1 = this PC)"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address.text = "127.0.0.1"
	join_row.add_child(_address)
	_join_button.text = "Join"
	_join_button.pressed.connect(func() -> void: _coop.request_join(_address.text))
	join_row.add_child(_join_button)
	add_child(join_row)
	var hint: Label = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(1, 1, 1, 0.75)
	hint.text = ("Both computers need the same version of the game. The host's addresses are shown above once hosting.\n"
			+ "Not on the same Wi-Fi? Both install Tailscale (free), sign in to the same Tailscale network, "
			+ "and join the host's Tailscale address (it starts with 100.).")
	add_child(hint)
	_version.modulate = Color(1, 1, 1, 0.6)
	add_child(_version)


func _refresh_friends(can_join: bool) -> void:
	for child: Node in _friends_box.get_children():
		child.queue_free()
	if not can_join:
		return
	var games: Array[Dictionary] = Net.steam.get_friend_games()
	if games.is_empty():
		var none: Label = Label.new()
		none.text = "No friends are hosting right now."
		_friends_box.add_child(none)
	for game: Dictionary in games:
		var lobby: int = SteamLobby.as_int(game["lobby_id"])
		var button: Button = Button.new()
		button.text = "Join %s" % str(game["name"])
		button.pressed.connect(func() -> void: _coop.request_join_steam(lobby))
		_friends_box.add_child(button)


func _heading(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 17)
	return label
