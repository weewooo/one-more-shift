extends "res://game/ui/menu_page.gd"
## The way to a match for two, as one page that follows Net.phase: type the friend's code -> connecting -> shared room ->
## loading screen. After a match both land in the room again. A room of one's own opens from the mode page (mode_picker.gd).
## Every page has a way back, and Net alone decides which page is right.
signal closed
signal update_wanted

const Text := preload("res://game/ui/online_text.gd")
const Slots := preload("res://game/ui/online_code.gd")
const Member := preload("res://game/ui/online_member.gd")
const Choice := preload("res://game/ui/option_choice.gd")
const Card := preload("res://game/ui/player_card.gd")
const CardData := preload("res://game/net/player_card_data.gd")
const Phase := Text.Phase
const SLOW_JOIN := 8.0

enum Page { NONE, START, CONNECT, ROOM, FAILED }

## What the player tried last, for TRY AGAIN. Survives the scene change after a match.
static var _last := {"host": true, "code": "", "mode": &"push", "options": {}}

var picker: Object             ## solo mode page: titles and texts of the modes
var page := Page.NONE
var net: Node
var slots: Slots
var join_button: Row
var start_button: Row
var ready_button: Row
var leave_button: Button
var copy_button: Row
var help_button: Row
var back_button: Button
var name_row: Row
var mode_buttons := {}
var map_choice: Choice
var friend_card: Member
var own_card: Member
var notice: Label              ## one plain sentence: what happens now
var keys: GridContainer

var _map_row: Label
var _wait := 0.0
var _typed := ""               ## code on the start page, kept when the window changes its size
var _note := ""                ## answer to the last thing the player did in the room, until something changes
var _leave_armed := false
var _had_friend := false
var _friend_name := ""
var _failure := {}
var _refused := ""             ## code that just failed, not offered again from the clipboard
var _overlay: Control

func _ready() -> void:
	net = get_node("/root/Net")
	net.phase_changed.connect(func(_phase: int) -> void: _sync())
	net.members_changed.connect(func() -> void:
		_note = ""
		_refresh())
	net.code_changed.connect(_code_arrived)
	net.failed.connect(_failed)
	super()
	if not net.failure.is_empty():
		_failed(net.failure.id, net.failure.text)
	else:
		_sync()

# --- pages -------------------------------------------------------------------------------------------------------------

func _sync() -> void:
	match Text.phase(net):
		Phase.OFF:
			if page not in [Page.START, Page.FAILED]:
				_open(Page.START)
		Phase.OPENING, Phase.LOBBY:
			if page == Page.ROOM:
				_refresh()
			else:
				_open(Page.ROOM)
		Phase.JOINING:
			_open(Page.CONNECT)

func _open(next: Page) -> void:
	page = next
	_wait = 0.0
	_note = ""
	_leave_armed = false
	_had_friend = page == Page.ROOM and not Text.alone(net)
	_close_card()
	rebuild()
	content.modulate.a = 0.0
	content.create_tween().tween_property(content, "modulate:a", 1.0, 0.12)
	match page:
		Page.START:
			if not _offer_clipboard():
				_focus.call_deferred(slots)
		Page.CONNECT: _focus.call_deferred(back_button)
		Page.ROOM: _focus_room.call_deferred()
		Page.FAILED: _focus.call_deferred(help_button)

func _fill() -> void:
	mode_buttons.clear()
	match page:
		Page.START: _build_start()
		Page.CONNECT: _build_connect()
		Page.ROOM: _build_room()
		Page.FAILED: _build_failed()

func _code_slots(y: float, h: float, editable := false) -> Slots:
	var made := Slots.new(Vector2(WIDE / 6.0 - Slots.GAP, h) * k, editable)
	made.name = "Code"
	put(made, col, y, WIDE, h)
	return made

# --- type the friend's code --------------------------------------------------------------------------------------------

func _build_start() -> void:
	masthead("WITH A FRIEND")
	headline("JOIN A FRIEND")
	section("THE CODE FROM YOUR FRIEND", 64)
	slots = _code_slots(94, 100, true)
	notice = UiStyle.label("", true, px(19))
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(notice, col, 206, WIDE, 52)
	join_button = row("Join", "JOIN", "", join_game, 268, "", true)
	row("Paste", "Paste the code", "", _paste, 336, "Copy the whole message from your friend, the game finds the code in it.")
	name_row = row("Name", "Your name", CardData.profile().name, _open_card, 386, Text.PRIVACY)
	keys = GridContainer.new()
	keys.columns = 16
	keys.add_theme_constant_override("h_separation", px(4))
	keys.add_theme_constant_override("v_separation", px(4))
	put(keys, col, 462, WIDE, 90)
	for letter in Text.LETTERS:
		_key(letter, func() -> void: slots.type(letter))
	_key("DEL", slots.erase)
	keys.visible = ToggleState.using_pad
	back_button = word("Back", "BACK", close, side - 4)
	slots.changed.connect(_code_changed)
	slots.submitted.connect(join_game)
	slots.paste_wanted.connect(_paste)
	slots.focus_neighbor_left = slots.get_path_to(back_button)
	for r: Control in [join_button, name_row, content.get_node("Paste")]:
		r.focus_neighbor_left = r.get_path_to(back_button)
	back_button.focus_neighbor_right = back_button.get_path_to(name_row)
	slots.set_code(_typed)
	_code_changed()

func _key(text: String, action: Callable) -> void:
	var key := Button.new()
	key.text = text
	key.custom_minimum_size = Vector2(0, px(40))
	key.size_flags_horizontal = SIZE_EXPAND_FILL
	key.add_theme_font_override("font", UiStyle.head_font())
	key.add_theme_font_size_override("font_size", px(26 if text.length() == 1 else 18))
	key.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	key.add_theme_color_override("font_focus_color", UiStyle.ACCENT)
	key.pressed.connect(action)
	keys.add_child(key)

## A code the friend sent is already in the clipboard: one press is enough. Own codes and refused ones are not offered.
func _offer_clipboard() -> bool:
	var copied := Text.clipboard().strip_edges()
	var found: String = net.find_code(copied)
	if copied == found.to_lower() and not range(2, 10).any(func(n: int) -> bool: return str(n) in found):
		return false               # an ordinary word like "number", codes are sent in capitals
	if found.is_empty() or found == _refused or Text.own_codes.has(found) or slots.code == found:
		return false
	slots.set_code(found)
	notice.text = "Found this code in your clipboard. Press Join."
	_focus.call_deferred(join_button)
	return true

func _paste() -> void:
	var found: String = net.find_code(Text.clipboard())
	if found.is_empty():
		notice.text = "There is no code in your clipboard. Copy the message from your friend, or type the code."
		slots.grab_focus()
		return
	slots.set_code(found)
	join_button.grab_focus()

func _code_changed() -> void:
	_typed = slots.code
	join_button.disabled = not slots.full()
	join_button.focus_mode = FOCUS_ALL if slots.full() else FOCUS_NONE
	join_button.queue_redraw()
	if not slots.note.is_empty():
		notice.text = slots.note
	elif slots.full():
		notice.text = "Press Join, or Enter."
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and (focus == slots or keys.is_ancestor_of(focus)):
			join_button.grab_focus()
	else:
		notice.text = "Type it here. Capital or small letters, both work."

## Opens a room for a mode. Without arguments the last one again.
func open_game(mode: StringName = _last.mode, options: Dictionary = _last.options) -> void:
	_last.host = true
	_last.mode = mode if net.modes().has(mode) else net.modes()[0]
	_last.options = options if _last.mode == mode else {}
	net.set_card(CardData.profile())
	_check(net.host(_last.mode, _last.options))

func join_game() -> void:
	if not slots.full():
		return
	_last.host = false
	_last.code = slots.code
	_join()

func _join() -> void:
	net.set_card(CardData.profile())
	_check(net.join(_last.code))

## Net reports every reason by signal. This covers a call it refused at once.
func _check(result: Error) -> void:
	if result != OK and page != Page.FAILED:
		_failed(&"no_service", "")

# --- own name and badge ------------------------------------------------------------------------------------------------

func _open_card() -> void:
	_overlay = Control.new()
	_overlay.theme = UiStyle.make_theme()
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_overlay)
	_overlay.add_child(UiStyle.backdrop(col - 102.0))
	# The card has fixed sizes, so this one column is scaled into the right part of the page.
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.scale = Vector2.ONE * k * 0.8
	column.position = Vector2(col, 40) * k
	_overlay.add_child(column)
	var card := Card.new()
	column.add_child(card)
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	column.add_child(UiStyle.big_button("DONE", _finish_card, 60))
	content.hide()
	_focus.call_deferred(card.nickname)
	card.nickname.select_all()

func _finish_card() -> void:
	_close_card()
	name_row.say("Your name", CardData.profile().name)
	name_row.grab_focus()

func _close_card() -> void:
	if _overlay == null:
		return
	(_overlay.find_child("PlayerCard", true, false) as Card).commit_profile()
	_overlay.queue_free()
	_overlay = null
	content.show()

# --- connecting --------------------------------------------------------------------------------------------------------

func _build_connect() -> void:
	masthead("WITH A FRIEND")
	headline("JOINING YOUR FRIEND")
	section("THE CODE FROM YOUR FRIEND", 64)
	slots = _code_slots(94, 100)
	slots.set_code(_last.code)
	notice = sentence("Looking for the game with this code.", 230, 96)
	back_button = word("Back", "CANCEL", _cancel, side - 4)

func _cancel() -> void:
	net.leave()
	_sync()

# --- the shared room ---------------------------------------------------------------------------------------------------

func _build_room() -> void:
	var host: bool = net.is_host()
	masthead("WITH A FRIEND")
	# what we play: the same words as on the mode page
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", px(4))
	put(list, side - 4, 122, col - side - 60, 480)
	for mode: StringName in net.modes():
		if mode in [&"custom", &"course"] and mode != net.mode and _saved(mode).is_empty():
			continue
		var b := Button.new()
		b.name = String(mode)
		b.text = str(Text.mode_info(mode, picker)[0]).to_upper()
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", UiStyle.head_font())
		b.pressed.connect(_pick.bind(mode))
		b.disabled = not host
		b.focus_mode = FOCUS_ALL if host else FOCUS_NONE
		_marks(b, "")
		list.add_child(b)
		mode_buttons[mode] = b
	section("CODE FOR YOUR FRIEND" if host else "CODE OF THIS ROOM", 64)
	slots = _code_slots(90, 84)
	copy_button = row("Copy", "Copy the invitation", "", _copy, 184, "Paste it into any chat. Your friend copies it, opens the game and presses JOIN A FRIEND.")
	section("PLAYERS", 252)
	own_card = Member.new(50, k)
	put(own_card, col, 276, WIDE, 50)
	friend_card = Member.new(50, k)
	put(friend_card, col, 326, WIDE, 50)
	notice = sentence("", 392, 56)
	_map_row = UiStyle.label("Map", true, px(23))
	_map_row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	put(_map_row, col, 446, 300, 50)
	map_choice = Choice.new(Text.DUEL_MAPS, px(22))
	map_choice.name = "Map"
	map_choice.accessibility_name = "Map"
	map_choice.disabled = not host
	map_choice.focus_mode = FOCUS_ALL if host else FOCUS_NONE
	map_choice.picked.connect(func(index: int) -> void: _set_mode(net.mode, {"map": index}))
	put(map_choice, col + WIDE - 304, 451, 290, 40)
	start_button = row("Start", "START", "", _start, 504, "", true)
	ready_button = row("Ready", "I AM READY", "", _toggle_ready, 504, "", true)
	start_button.visible = host
	ready_button.visible = not host
	leave_button = word("Leave", "LEAVE", _leave, side - 4, 320)
	var main := start_button if host else ready_button
	leave_button.focus_neighbor_right = leave_button.get_path_to(copy_button)
	for r: Control in [copy_button, main, map_choice]:
		if r != map_choice:
			r.focus_neighbor_left = r.get_path_to(leave_button)
	copy_button.focus_neighbor_top = copy_button.get_path_to(main)
	main.focus_neighbor_bottom = main.get_path_to(leave_button)
	if host:
		for b: Button in mode_buttons.values():
			b.focus_neighbor_right = b.get_path_to(copy_button)
	_refresh()

func _focus_room() -> void:
	if page != Page.ROOM:
		return
	for button: Button in [start_button, ready_button, copy_button, leave_button]:
		if button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()
			return

func _refresh() -> void:
	if page != Page.ROOM or Text.phase(net) not in [Phase.OPENING, Phase.LOBBY]:
		return
	var host: bool = net.is_host()
	var friend := Text.friend(net)
	var title := Text.name_of(friend)
	var opening := Text.phase(net) == Phase.OPENING
	slots.set_code(net.code)
	copy_button.disabled = str(net.code).is_empty()
	copy_button.focus_mode = FOCUS_NONE if copy_button.disabled else FOCUS_ALL
	copy_button.queue_redraw()
	own_card.show_member(_own_entry(), host)
	friend_card.empty_text = "Getting a code" if opening else "Waiting for your friend"
	friend_card.show_member(friend, not host)
	var mode: StringName = net.mode
	for key: StringName in mode_buttons:
		var b: Button = mode_buttons[key]
		var tone := UiStyle.TEXT if key == mode else Color(UiStyle.TEXT_DIM, 0.62 if host else 0.3)
		b.add_theme_color_override("font_color", tone)
		b.add_theme_color_override("font_disabled_color", tone)
		b.add_theme_font_size_override("font_size", px(64 if key == mode else 38))
		b.accessibility_description = "Chosen" if key == mode else ""
	var map := clampi(int(net.options.get("map", 0)) if mode == &"duel" else 0, 0, Text.DUEL_MAPS.size() - 1)
	_map_row.visible = mode == &"duel"
	_map_row.text = "Map" if host else "Map:  " + Text.DUEL_MAPS[map]
	map_choice.visible = mode == &"duel" and host
	map_choice.show_choice(map)
	start_button.disabled = friend.is_empty()
	start_button.say("START", "WAITING FOR YOUR FRIEND" if friend.is_empty() else "")
	start_button.focus_mode = FOCUS_NONE if friend.is_empty() else FOCUS_ALL
	start_button.queue_redraw()
	start_button.set_meta(&"tell", Text.mode_info(mode, picker)[2])
	var own_ready: bool = Text.me(net).get("ready", false)
	ready_button.say("WAIT, NOT YET" if own_ready else "I AM READY")
	ready_button.set_meta(&"tell", Text.mode_info(mode, picker)[2])
	if marked in [start_button, ready_button]:
		help.text = str(marked.get_meta(&"tell"))
	if opening:
		notice.text = "Getting a code for your friend."
	elif friend.is_empty():
		notice.text = "The code is copied. Paste it into a chat with your friend." if not _had_friend else "%s left. Your code still works." % _friend_name
	elif host:
		notice.text = "%s is ready. Start whenever you like." % title if friend.get("ready", false) else "%s is here. Start, or pick another mode on the left." % title
	else:
		notice.text = "You are ready. %s starts the game." % title if own_ready else "%s picks the mode and starts. Tell them when you are ready." % title
	if not _note.is_empty():
		notice.text = _note
	if not friend.is_empty():
		_friend_name = title
	if not friend.is_empty() and not _had_friend:
		_had_friend = true
		_arrived()
	elif get_viewport().gui_get_focus_owner() == null:
		_focus_room()

## The own seat is filled at once, also in the moment before Net has built its list.
func _own_entry() -> Dictionary:
	var own := Text.me(net)
	if own.is_empty():
		var card := CardData.profile()
		own = {"seat": 0, "name": card.name, "card": card, "local": true, "state": &"lobby"}
	return own

## The host usually waits in a chat window at this moment.
func _arrived() -> void:
	if DisplayServer.get_name() != "headless" and not get_window().has_focus():
		DisplayServer.window_request_attention()
	if net.is_host() and get_viewport().gui_get_focus_owner() in [copy_button, leave_button, null]:
		start_button.grab_focus()

func _tell(text: String) -> void:
	_note = text
	notice.text = text

func _pick(mode: StringName) -> void:
	var lock := Text.mode_lock(mode)
	if not lock.is_empty():
		_tell(lock)
		return
	var options := {}
	if mode in [&"custom", &"course"]:
		options = _saved(mode)
	elif mode == &"duel":
		options = {"map": int(_last.options.get("map", 0)) if _last.mode == &"duel" else 0}
	_set_mode(mode, options)

func _saved(mode: StringName) -> Dictionary:
	var data: Dictionary = load("res://game/net/shared_mode.gd").host_data(String(mode))
	return {} if data.is_empty() else {"route" if mode == &"custom" else "map": data}

func _set_mode(mode: StringName, options: Dictionary) -> void:
	_last.mode = mode
	_last.options = options
	_note = ""
	net.set_mode(mode, options)
	_refresh()

func _start() -> void:
	if start_button.disabled:
		return
	start_button.disabled = true
	if net.start(net.mode, net.options) != OK:
		start_button.disabled = false
		_tell("This did not start. Try again, or pick another mode.")

func _toggle_ready() -> void:
	net.set_ready(not Text.me(net).get("ready", false))
	_refresh()

func _copy() -> void:
	Text.copy_invitation(net)
	_tell("Copied. Paste it into a chat with your friend.")

func _code_arrived(code: String) -> void:
	if not code.is_empty() and net.is_host() and Text.alone(net):
		Text.copy_invitation(net)
	if page == Page.ROOM:
		_refresh()
		if get_viewport().gui_get_focus_owner() in [null, leave_button] and not copy_button.disabled:
			copy_button.grab_focus()

## With a friend in the room the first press only asks, so that one wrong key does not send anybody away.
func _leave() -> void:
	if not Text.alone(net) and not _leave_armed:
		_leave_armed = true
		leave_button.text = "REALLY LEAVE?"
		leave_button.grab_focus()
		return
	var own: bool = net.is_host()
	_cancel()
	if own:
		close()                    # back to the page this room was opened from

# --- something went wrong ----------------------------------------------------------------------------------------------

func _failed(id: StringName, text: String) -> void:
	net.failure = {}               # shown once
	_failure = {"id": id, "text": text}
	_open(Page.FAILED)

func _build_failed() -> void:
	var said := Text.failure(_failure.id, _failure.text)
	masthead("WITH A FRIEND")
	headline(said[0]).add_theme_font_size_override("font_size", px(52))
	var y := 144.0
	if not _last.host and _failure.id in [&"not_found", &"bad_code"]:
		_refused = _last.code
		_typed = ""
		slots = _code_slots(94, 84)
		slots.set_code(_last.code)
		slots.wrong = true
		y = 206.0
	notice = sentence(said[1], y, 100)
	help_button = row("Help", said[2], "", _help.bind(said[3]), y + 112, "", true)
	if said[3] != &"code":
		row("Join", "Type a code", "", _open.bind(Page.START), y + 182)
	back_button = word("Back", "BACK", close, side - 4)

func _help(what: StringName) -> void:
	match what:
		&"again":
			if _last.host or str(_last.code).is_empty():
				open_game()
			else:
				_join()
		&"open":
			open_game()
		&"update":
			close()
			update_wanted.emit()
		_:
			_open(Page.START)

## Deferred focus: the page may have changed again in the meantime.
func _focus(control) -> void:   # untyped: it may be freed by now
	if is_instance_valid(control) and control.is_visible_in_tree() and control.focus_mode != FOCUS_NONE:
		control.grab_focus()

# --- frame, keys, way back ---------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	_wait += delta
	if page == Page.CONNECT and _wait > SLOW_JOIN:
		notice.text = "This takes longer than usual. Your friend must still have the room open. You can wait or cancel."
	elif page == Page.START and keys.visible != ToggleState.using_pad:
		keys.visible = ToggleState.using_pad

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and page == Page.START and is_node_ready() and slots.code.is_empty():
		_offer_clipboard()

func close() -> void:
	if Text.phase(net) != Phase.OFF:
		net.leave()
	if is_queued_for_deletion():
		return
	_close_card()
	hide()
	queue_free()
	closed.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	# Typing works without a click into the slots first.
	if page == Page.START and _overlay == null and slots.take_key(event):
		get_viewport().set_input_as_handled()
		if not slots.full():
			slots.grab_focus()

func _input(event: InputEvent) -> void:
	if not visible or not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		return
	get_viewport().set_input_as_handled()
	if _overlay != null:
		_finish_card()
	elif page == Page.ROOM:
		_leave()
	elif page == Page.CONNECT:
		_cancel()
	else:
		close()
