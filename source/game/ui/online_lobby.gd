extends Control
## Net owns the session and scene change. This panel only starts or cancels an attempt.
signal closed

const ALPHABET := "23456789ABCDEFGHJKMNPQRSTUVWXYZ"

@onready var net := get_node("/root/Net")
var host: Button
var duel: Button
var coop: Button
var endless: Button
var settings := VBoxContainer.new()
var card := preload("res://game/ui/player_card.gd").new()
var nickname: LineEdit = card.nickname
var zombie: Button
var mode_choice := OptionButton.new()
var mode_host: Button
var mode_help := UiStyle.label("", true, 18)
var map_choice := OptionButton.new()
var entry := LineEdit.new()
var join_row := HBoxContainer.new()
var invite := HBoxContainer.new()
var code_label := UiStyle.heading("", 52, UiStyle.ACCENT)
var status := UiStyle.label("", true, 21)
var back: Button
var hosting := false
var pending := false
var keep_code := CheckBox.new()
var approval := HBoxContainer.new()
var _guest := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.05, 0.66)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var surface := UiStyle.menu_surface(self, Vector2(1140, 900))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	surface.add_child(center)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	center.add_child(columns)
	columns.add_child(card)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 4, 26))
	columns.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 590
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UiStyle.masthead("PRIVATE SESSION   /   2 PLAYERS", 22))
	box.add_child(UiStyle.heading("Private multiplayer", 42, UiStyle.TEXT))
	box.add_child(settings)
	settings.add_theme_constant_override("separation", 8)
	for title in net.MAP_NAMES:
		map_choice.add_item(title)
	map_choice.focus_mode = FOCUS_ALL
	keep_code.text = "Keep invite open and approve each guest"
	keep_code.tooltip_text = "Accept within six seconds. Brief lobby outages reconnect automatically while gameplay stays connected. If a guest leaves, reuse the code for a new match."
	settings.add_child(keep_code)
	_setting("Training / 1v1 map", map_choice)
	host = UiStyle.big_button("HOST TRAINING  •  MOVEMENT ONLY", _start.bind(true), 46)
	UiStyle.primary(host)
	settings.add_child(host)
	duel = UiStyle.big_button("HOST 1V1 DEATHMATCH", _start.bind(true, true), 46)
	settings.add_child(duel)
	coop = UiStyle.big_button("HOST CO-OP  •  TRAINING HALL  /  3 WAVES", _start.bind(true, false, true), 46)
	settings.add_child(coop)
	endless = UiStyle.big_button("HOST ENDLESS CO-OP", _start.bind(true, false, true, true), 46)
	settings.add_child(endless)
	zombie = UiStyle.big_button("HOST ZOMBIE CO-OP", _start.bind(true, false, true, true, "zombie"), 46)
	settings.add_child(zombie)
	# Keep vertical navigation in the host column even when a long card
	# label changes the nearest control in the adjacent profile.
	host.focus_neighbor_top = host.get_path_to(map_choice)
	duel.focus_neighbor_bottom = duel.get_path_to(coop)
	coop.focus_neighbor_bottom = coop.get_path_to(endless)
	endless.focus_neighbor_bottom = endless.get_path_to(zombie)
	host.focus_neighbor_left = host.get_path_to(nickname)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	settings.add_child(modes)
	mode_choice.size_flags_horizontal = SIZE_EXPAND_FILL
	mode_choice.accessibility_name = "Additional co-op mode"
	for choice in [["Push", "push"], ["Daily Push", "daily"], ["Arena", "arena"],
			["Saved route", "custom"], ["Saved map", "course"]]:
		var locked: bool = choice[1] == "arena" and not ArenaUnlock.is_arena_unlocked()
		var lock_text := " · Reach hall %d in Push" % ArenaUnlock.ROOMS_NEEDED if locked else ""
		mode_choice.add_item(str(choice[0]) + lock_text)
		var index := mode_choice.item_count - 1
		mode_choice.set_item_metadata(index, choice[1])
		mode_choice.set_item_disabled(index, locked)
	modes.add_child(mode_choice)
	zombie.focus_neighbor_bottom = zombie.get_path_to(mode_choice)
	mode_host = UiStyle.big_button("HOST CO-OP", _host_selected, 46)
	modes.add_child(mode_host)
	mode_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_help.custom_minimum_size.y = 48
	settings.add_child(mode_help)
	mode_choice.item_selected.connect(_mode_changed)
	_mode_changed(mode_choice.selected)
	for b: Button in [host, duel, coop, endless, zombie, mode_host]:
		b.add_theme_font_size_override("font_size", 25)
	settings.add_child(UiStyle.rule(590, UiStyle.EDGE))
	settings.add_child(join_row)
	join_row.add_theme_constant_override("separation", 8)
	_field(entry, "Lobby code or server invite")
	entry.text_changed.connect(func(value: String): entry.secret = value.contains("#"))
	entry.text_submitted.connect(func(_text: String): _start(false))
	join_row.add_child(entry)
	join_row.add_child(UiStyle.big_button("PASTE", _paste, 46))
	join_row.add_child(UiStyle.big_button("JOIN", _start.bind(false), 46))
	box.add_child(invite)
	invite.hide()
	code_label.size_flags_horizontal = SIZE_EXPAND_FILL
	invite.add_child(code_label)
	invite.add_child(UiStyle.big_button("COPY CODE", _copy))
	box.add_child(approval)
	approval.hide()
	var accept := UiStyle.big_button("ACCEPT", _review.bind(true), 46)
	accept.size_flags_horizontal = SIZE_EXPAND_FILL
	approval.add_child(accept)
	approval.add_child(UiStyle.big_button("REMOVE GUEST", _review.bind(false), 46))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 58
	status.text = "Host a session or join with a six-character code. Both players need the same build."
	box.add_child(status)
	back = UiStyle.big_button("BACK", _cancel)
	box.add_child(back)
	net.lobby_ready.connect(_ready_code)
	net.ended.connect(show_error)
	net.guest_requested.connect(_request)
	net.guest_waiting.connect(_waiting)
	set_process(false)
	host.grab_focus.call_deferred()

func _setting(title: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := UiStyle.label(title, true, 20)
	label.custom_minimum_size.x = 185
	row.add_child(label)
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(control)
	settings.add_child(row)

func _field(field: LineEdit, hint: String) -> void:
	field.placeholder_text = hint
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.INK, UiStyle.EDGE, 1, 2, 10))
	field.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, UiStyle.ACCENT, 2, 2, 10))

func _valid_code(code: String) -> bool:
	return code.length() == 6 and Array(code.split("")).all(func(c: String): return ALPHABET.contains(c))

func _server_invite(value: String) -> Dictionary:
	if value.length() > 54 or value.count("#") != 1 or value.count(":") != 1:
		return {}
	var endpoint := value.get_slice("#", 0)
	var address := endpoint.get_slice(":", 0)
	var port := endpoint.get_slice(":", 1)
	var token := value.get_slice("#", 1)
	const FriendsTransport := preload("res://game/net/dedicated/friends_transport.gd")
	if not FriendsTransport.valid_ip(address) or not FriendsTransport.valid_token(token) or str(port.to_int()) != port or port.to_int() < 1 or port.to_int() > 65535:
		return {}
	return {"address": address, "port": port.to_int(), "token": token}

func _paste() -> void:
	var code := DisplayServer.clipboard_get().strip_edges()
	var server := _server_invite(code)
	if server.is_empty() and not _valid_code(code.to_upper()):
		show_error("Copy a six-character lobby code or a private server invite first.")
		entry.grab_focus()
		return
	entry.secret = not server.is_empty()
	entry.text = code if entry.secret else code.to_upper()
	status.modulate = Color.WHITE
	status.text = "Connect directly to %s:%d? Only join servers you trust." % [server.address, server.port] if entry.secret else "Code pasted. Select Join to connect."
	join_row.get_child(-1).grab_focus()

func _mode_changed(index: int) -> void:
	if index < 0:
		return
	var mode := str(mode_choice.get_item_metadata(index))
	mode_host.disabled = false
	match mode:
		"push":
			mode_help.text = "Push together for a shared score. Online runs stay off solo leaderboards."
		"daily":
			mode_help.text = "Play the host’s daily route together. Your solo records stay separate."
		"arena":
			mode_help.text = "Face an elite every fifth wave. Choose rewards between waves with either weapon slot or interact."
		"custom", "course":
			var data := _host_data(mode)
			mode_host.disabled = data.is_empty()
			if mode == "course":
				mode_help.text = "Shoot targets and reach the green goal together." if not data.is_empty() else "Open Play › Route editor › Map builder. Create a course and choose Save map first."
			else:
				mode_help.text = "Play the three halls saved on this PC together." if not data.is_empty() else "Open Play › Route editor and save three co-op halls, such as Drydock, Press Foundry and Pumping Station."

func _host_data(mode: String) -> Dictionary:
	return preload("res://game/net/shared_mode.gd").host_data(mode)

func _host_selected() -> void:
	var index := mode_choice.selected
	if index < 0 or mode_choice.is_item_disabled(index):
		return
	var mode := str(mode_choice.get_item_metadata(index))
	if mode == "arena" and not ArenaUnlock.is_arena_unlocked():
		return
	_start(true, false, true, true, mode)

func _start(as_host: bool, deathmatch := false, cooperative := false, endless_mode := false, mode := "") -> void:
	if pending:
		return
	var data := {}
	if as_host and mode in ["custom", "course"]:
		data = _host_data(mode)
		if data.is_empty():
			_mode_changed(mode_choice.selected)
			mode_choice.grab_focus()
			return
	var code := entry.text.strip_edges()
	var server := {} if as_host else _server_invite(code)
	if not as_host and server.is_empty() and not _valid_code(code.to_upper()):
		show_error("Enter a six-character lobby code or a LAN invite (IPv4:port#key).")
		entry.grab_focus()
		return
	hosting = as_host
	pending = true
	var profile: Dictionary = card.commit_profile()
	if net.has_method("set_player_card"):
		net.set_player_card(profile)
	else:
		net.set_display_name(profile.name)
	card.set_pending(true)
	if hosting:
		net.set_map(0 if cooperative else map_choice.selected)
	settings.hide()
	back.text = "CANCEL"
	back.grab_focus()
	status.modulate = Color.WHITE
	status.text = "Creating a private session…" if hosting else "Connecting to the host…"
	var err: Error
	if hosting:
		if mode == "zombie":
			err = net.host_zombie()
		elif not mode.is_empty():
			err = net.host_mode(mode, data)
		else:
			err = net.host_online(deathmatch, cooperative, endless_mode)
	elif not server.is_empty():
		entry.clear()
		entry.secret = false
		status.text = "Joining the private server. Waiting for the other player…"
		err = net.join_friends(server.address, server.port, server.token)
	else:
		err = net.join_online(code.to_upper())
	if err == OK and hosting and keep_code.button_pressed:
		net.keep_invite = true
	if err != OK:
		show_error("Could not connect. " + error_string(err))

func _ready_code(code: String) -> void:
	if hosting and pending:
		code_label.text = code
		invite.show()
		invite.get_child(-1).grab_focus.call_deferred()
		if net.keep_invite:
			_waiting("Code active. You have six seconds to accept each guest.")
		else:
			status.text = "Send this code to your friend. The session starts when they join."

func _waiting(reason: String) -> void:
	set_process(false)
	approval.hide()
	invite.show()
	back.text = "CLOSE SESSION"
	status.modulate = Color.WHITE
	status.text = reason
	invite.get_child(-1).grab_focus.call_deferred()

func _request(nickname: String) -> void:
	_guest = nickname
	invite.hide()
	approval.show()
	approval.get_child(0).grab_focus.call_deferred()
	set_process(true)

func _process(_dt: float) -> void:
	status.text = "%s wants to join. Accept within %d s." % [_guest, net.guest_seconds_left()]

func _review(accept: bool) -> void:
	set_process(false)
	approval.hide()
	back.grab_focus()
	status.text = "Starting match…" if accept else "Removing guest…"
	net.review_guest(accept)

func _copy() -> void:
	DisplayServer.clipboard_set(code_label.text)
	status.text = "Code copied. Waiting for your friend…"

func show_error(reason: String) -> void:
	net.last_error = ""
	set_process(false)
	approval.hide()
	if not net.invite_code().is_empty():
		card.set_pending(true)
		settings.hide()
		pending = true
		hosting = true
		code_label.text = net.invite_code()
		_waiting(reason)
		return
	pending = false
	invite.hide()
	settings.show()
	card.set_pending(false)
	back.text = "BACK"
	status.modulate = UiStyle.DANGER
	status.text = reason
	host.grab_focus()

func _cancel() -> void:
	card.commit_profile()
	if pending:
		net.shutdown()
	hide()
	closed.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (not entry.has_focus() and not nickname.has_focus() and not card.callsign.has_focus() and event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		_cancel()
