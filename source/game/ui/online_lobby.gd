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
var nickname := LineEdit.new()
var map_choice := OptionButton.new()
var entry := LineEdit.new()
var join_row := HBoxContainer.new()
var invite := HBoxContainer.new()
var code_label := UiStyle.heading("", 52, UiStyle.ACCENT)
var status := UiStyle.label("", true, 21)
var back: Button
var hosting := false
var pending := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.05, 0.66)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var surface := UiStyle.menu_surface(self, Vector2(720, 740))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	surface.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 4, 26))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 590
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UiStyle.masthead("PRIVATE SESSION   /   2 PLAYERS", 22))
	box.add_child(UiStyle.heading("Private multiplayer", 42, UiStyle.TEXT))
	box.add_child(settings)
	settings.add_theme_constant_override("separation", 8)
	_field(nickname, "Optional name · 16 characters / 24 UTF-8 bytes")
	nickname.max_length = 16
	nickname.text = net.display_name()
	nickname.text_submitted.connect(func(_text: String): map_choice.grab_focus())
	_setting("Display name", nickname)
	for title in net.MAP_NAMES:
		map_choice.add_item(title)
	map_choice.focus_mode = FOCUS_ALL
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
	settings.add_child(UiStyle.rule(590, UiStyle.EDGE))
	settings.add_child(join_row)
	join_row.add_theme_constant_override("separation", 8)
	_field(entry, "6-character invite code")
	entry.text_submitted.connect(func(_text: String): _start(false))
	join_row.add_child(entry)
	join_row.add_child(UiStyle.big_button("PASTE", _paste, 46))
	join_row.add_child(UiStyle.big_button("JOIN", _start.bind(false), 46))
	box.add_child(invite)
	invite.hide()
	code_label.size_flags_horizontal = SIZE_EXPAND_FILL
	invite.add_child(code_label)
	invite.add_child(UiStyle.big_button("COPY CODE", _copy))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 58
	status.text = "Share your code as host or enter a code to join."
	box.add_child(status)
	back = UiStyle.big_button("BACK", _cancel)
	box.add_child(back)
	net.lobby_ready.connect(_ready_code)
	net.ended.connect(show_error)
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

func _paste() -> void:
	var code := DisplayServer.clipboard_get().strip_edges().to_upper()
	if not _valid_code(code):
		show_error("Copy a six-character invitation code first.")
		entry.grab_focus()
		return
	entry.text = code
	status.modulate = Color.WHITE
	status.text = "Code pasted. Select Join to connect."
	join_row.get_child(-1).grab_focus()

func _start(as_host: bool, deathmatch := false, cooperative := false, endless_mode := false) -> void:
	if pending:
		return
	var code := entry.text.strip_edges().to_upper()
	if not as_host:
		if not _valid_code(code):
			show_error("Use six letters or digits. Codes exclude 0, 1, I, L and O.")
			entry.grab_focus()
			return
	hosting = as_host
	pending = true
	net.set_display_name(nickname.text)
	nickname.text = net.display_name()
	if hosting:
		net.set_map(0 if cooperative else map_choice.selected)
	settings.hide()
	back.text = "CANCEL"
	back.grab_focus()
	status.modulate = Color.WHITE
	status.text = "Creating a private session…" if hosting else "Connecting to the host…"
	var err: Error
	if hosting:
		err = net.host_online(deathmatch, cooperative, endless_mode)
	else:
		err = net.join_online(code)
	if err != OK:
		show_error("Could not connect. " + error_string(err))

func _ready_code(code: String) -> void:
	if hosting and pending:
		code_label.text = code
		invite.show()
		invite.get_child(-1).grab_focus.call_deferred()
		status.text = "Send this code to your friend. The session starts when they join."

func _copy() -> void:
	DisplayServer.clipboard_set(code_label.text)
	status.text = "Code copied. Waiting for your friend…"

func show_error(reason: String) -> void:
	net.last_error = ""
	pending = false
	invite.hide()
	settings.show()
	back.text = "BACK"
	status.modulate = UiStyle.DANGER
	status.text = reason
	host.grab_focus()

func _cancel() -> void:
	if pending:
		net.shutdown()
	hide()
	closed.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (not entry.has_focus() and not nickname.has_focus() and event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		_cancel()
