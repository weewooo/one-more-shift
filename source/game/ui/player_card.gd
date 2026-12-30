extends PanelContainer
## The local preview and the network layer share the same bounded card format.
const Data := preload("res://game/net/player_card_data.gd")
const COLORS := ["Amber", "Mint", "Sky", "Coral", "Lilac", "Silver"]

var nickname := LineEdit.new()
var callsign := LineEdit.new()
var badge := OptionButton.new()
var preview := Control.new()
var accent := 0
var _data := {}
var _saved := {}
var _state := UiStyle.label("", true, 18)
var _delay := Timer.new()
var _fields := VBoxContainer.new()

func _ready() -> void:
	name = "PlayerCard"
	add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 4, 24))
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 354
	box.add_theme_constant_override("separation", 13)
	add_child(box)
	box.add_child(UiStyle.masthead("PLAYER PROFILE", 22))
	box.add_child(UiStyle.heading("Nametag", 42, UiStyle.TEXT))
	preview.name = "Preview"
	preview.custom_minimum_size.y = 100
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	preview.draw.connect(_paint)
	box.add_child(preview)
	box.add_child(_fields)
	_fields.add_theme_constant_override("separation", 9)
	_saved = Data.profile()
	_field(nickname, "Display name · up to 16 characters", _saved.name, 16)
	_field(callsign, "Callsign · 2–10 letters or digits", _saved.callsign, 10)
	callsign.placeholder_text = "Letters and digits"
	nickname.text_submitted.connect(func(_value: String): callsign.grab_focus())
	callsign.text_submitted.connect(func(_value: String): badge.grab_focus())
	_fields.add_child(UiStyle.label("Badge", true, 20))
	badge.accessibility_name = "Badge"
	for title in Data.BADGES:
		badge.add_item(title.capitalize())
	badge.select(maxi(0, Data.BADGES.find(_saved.badge)))
	badge.item_selected.connect(func(_index: int): _edited())
	_fields.add_child(badge)
	_fields.add_child(UiStyle.label("Accent colour", true, 20))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_fields.add_child(grid)
	var group := ButtonGroup.new()
	accent = maxi(0, Data.ACCENTS.find(_saved.accent))
	for i in Data.ACCENTS.size():
		var b := Button.new()
		b.text = COLORS[i]
		b.accessibility_name = "Accent colour · " + COLORS[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == accent
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 42
		b.add_theme_font_size_override("font_size", 18)
		var color := Color(Data.ACCENTS[i])
		var swatch := UiStyle.box(UiStyle.INK, color, 0, 1, 7)
		swatch.border_width_bottom = 4
		b.add_theme_stylebox_override("normal", swatch)
		b.add_theme_stylebox_override("pressed", UiStyle.box(color, color, 1, 1, 7))
		b.add_theme_stylebox_override("hover_pressed", UiStyle.box(color, UiStyle.TEXT, 1, 1, 7))
		b.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, UiStyle.TEXT, 2, 1, 7))
		b.add_theme_color_override("font_pressed_color", UiStyle.INK)
		b.add_theme_color_override("font_hover_pressed_color", UiStyle.INK)
		b.pressed.connect(_pick.bind(i))
		grid.add_child(b)
	_delay.one_shot = true
	_delay.wait_time = 0.45
	_delay.timeout.connect(_save)
	add_child(_delay)
	box.add_child(_state)
	var privacy := UiStyle.label("Your friend sees this name tag and may see your IP address. Share invites privately.", true, 18)
	privacy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(privacy)
	_edited()

func _field(field: LineEdit, title: String, value: String, length: int) -> void:
	_fields.add_child(UiStyle.label(title, true, 20))
	field.accessibility_name = title
	field.max_length = length
	field.tooltip_text = "Up to 16 characters and 24 UTF-8 bytes." if field == nickname else "Use A–Z and 0–9."
	field.text = value
	field.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.INK, UiStyle.EDGE, 1, 2, 10))
	field.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, UiStyle.ACCENT, 2, 2, 10))
	field.text_changed.connect(func(_value: String): _edited())
	field.focus_exited.connect(_normalize)
	_fields.add_child(field)

func _pick(index: int) -> void:
	accent = index
	_edited()

func _edited() -> void:
	_data = Data.sanitize({"name": nickname.text, "callsign": callsign.text,
			"badge": Data.BADGES[badge.selected], "accent": Data.ACCENTS[accent]})
	preview.queue_redraw()
	_state.modulate = Color.WHITE
	if _data == _saved:
		_delay.stop()
		_state.text = "Saved on this PC"
	else:
		_state.text = "Saving…"
		_delay.start()

func _normalize() -> void:
	if not _delay.is_inside_tree():
		return
	_edited()
	nickname.text = _data.name
	callsign.text = _data.callsign

func _save() -> void:
	if _saved == _data:
		return
	if Data.save(_data) == OK:
		_saved = _data.duplicate()
		_state.text = "Saved on this PC"
	else:
		_state.text = "Save failed · session only"
		_state.modulate = UiStyle.DANGER

func commit_profile() -> Dictionary:
	_normalize()
	_delay.stop()
	_save()
	return _data.duplicate()

func set_pending(pending: bool) -> void:
	_fields.visible = not pending

func _paint() -> void:
	if _data.is_empty():
		return
	var tone := Color(str(_data.accent))
	var w := preview.size.x
	preview.draw_rect(Rect2(0, 0, w, 100), UiStyle.INK)
	preview.draw_rect(Rect2(0, 0, 4, 100), tone)
	preview.draw_rect(Rect2(18, 19, 62, 62), Color(tone, 0.10))
	preview.draw_rect(Rect2(18, 19, 62, 62), Color(tone, 0.5), false, 1)
	_emblem(Vector2(49, 50), tone)
	var font := UiStyle.head_font()
	var fs := 32
	while fs > 15 and UiStyle.text_width(_data.name, fs, font) > w - 105:
		fs -= 1
	preview.draw_string(font, Vector2(94, 47), _data.name, HORIZONTAL_ALIGNMENT_LEFT, w - 105, fs, UiStyle.TEXT)
	preview.draw_string(font, Vector2(94, 74), "%s   ·   %s" % [_data.badge, _data.callsign], HORIZONTAL_ALIGNMENT_LEFT, w - 105, 20, tone)

func _emblem(at: Vector2, tone: Color) -> void:
	match _data.badge:
		"WING":
			for i in 3:
				var p := at + Vector2(-19 + i * 4, -10 + i * 9)
				preview.draw_line(p, p + Vector2(38 - i * 8, 0), tone, 5, true)
		"BOLT":
			preview.draw_polyline(PackedVector2Array([at + Vector2(9,-20), at + Vector2(-10,1), at + Vector2(10,-1), at + Vector2(-9,20)]), tone, 5, true)
		"STAR":
			var star := PackedVector2Array()
			for i in 11:
				star.append(at + Vector2.UP.rotated(i * PI / 5.0) * (21.0 if i % 2 == 0 else 10.0))
			preview.draw_polyline(star, tone, 3, true)
		"FANG":
			for x in [-11, 11]:
				preview.draw_colored_polygon(PackedVector2Array([at + Vector2(x - 7,-14), at + Vector2(x + 7,-14), at + Vector2(x,17)]), tone)
