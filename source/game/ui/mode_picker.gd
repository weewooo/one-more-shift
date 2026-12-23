extends Control
## Keyboard, controller and pointer focus all select the same preview.
signal closed

var choices: Dictionary = {}
var selected := ""
var _list: VBoxContainer
var _art: Control
var _kind: Label
var _name: Label
var _detail: Label
var _back: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.INK, 0.48)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var surface := UiStyle.menu_surface(self, Vector2(1360, 900))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.add_child(center)
	var layout := VBoxContainer.new()
	layout.custom_minimum_size.x = 1150
	layout.add_theme_constant_override("separation", 20)
	center.add_child(layout)
	layout.add_child(UiStyle.masthead(UiStyle.PRODUCT_NAME, 24))
	layout.add_child(UiStyle.heading("PICK A GAME MODE", 72, UiStyle.TEXT))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 76)
	layout.add_child(columns)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = 440
	_list.add_theme_constant_override("separation", 5)
	columns.add_child(_list)
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(634, 476)
	columns.add_child(preview)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	preview.add_child(content)
	_art = Control.new()
	_art.custom_minimum_size.y = 222
	_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art.draw.connect(_illustrate)
	content.add_child(_art)
	_kind = UiStyle.heading("", 21)
	content.add_child(_kind)
	_name = UiStyle.heading("", 48, UiStyle.TEXT)
	content.add_child(_name)
	_detail = UiStyle.label("", true, 24)
	_detail.custom_minimum_size.y = 90
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_detail)
	_back = UiStyle.big_button("BACK", close, 48)
	_back.custom_minimum_size.x = 216
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	layout.add_child(_back)

func add_mode(id: String, title: String, category: String, description: String, action: Callable) -> void:
	var button := UiStyle.big_button(title.to_upper(), action, 62)
	button.name = id
	button.accessibility_description = description
	button.focus_entered.connect(func() -> void:
		selected = id
		_kind.text = category.to_upper()
		_name.text = title.to_upper()
		_detail.text = description
		_art.queue_redraw())
	_list.add_child(button)
	choices[id] = button

func finish_list(arena_locked: bool) -> void:
	if arena_locked:
		var hint := UiStyle.label("Reach hall %d in Push to unlock Arena." % ArenaUnlock.ROOMS_NEEDED, true, 22)
		hint.name = "ArenaHint"
		hint.custom_minimum_size.y = 56
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list.add_child(hint)
	var order := choices.values()
	order.append(_back)
	for i in order.size():
		var current: Button = order[i]
		var below := current.get_path_to(order[(i + 1) % order.size()])
		var above := current.get_path_to(order[i - 1])
		current.focus_neighbor_top = above
		current.focus_previous = above
		current.focus_neighbor_bottom = below
		current.focus_next = below

func open() -> void:
	show()
	var target: Button = choices.get(selected, choices["push"])
	target.grab_focus()

func close() -> void:
	hide()
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()

func _illustrate() -> void:
	var ink := UiStyle.INK
	var amber := UiStyle.ACCENT
	var pale := UiStyle.TEXT
	var center := _art.size * 0.5
	_art.draw_rect(Rect2(Vector2.ZERO, _art.size), ink)
	for x in range(0, int(_art.size.x), 28):
		_art.draw_line(Vector2(x, 0), Vector2(x, _art.size.y), Color(UiStyle.EDGE, 0.25))
	for y in range(0, int(_art.size.y), 28):
		_art.draw_line(Vector2(0, y), Vector2(_art.size.x, y), Color(UiStyle.EDGE, 0.25))
	_art.draw_set_transform(center)
	var x := Vector2.RIGHT
	var y := Vector2.DOWN
	match selected:
		"push":
			for i in [-1, 0, 1]:
				var p: Vector2 = x * (i * 60 - 24)
				_art.draw_polyline([p - y * 62, p + x * 48, p + y * 62], amber if i == 1 else pale, 18, true)
		"roaming":
			# a district map: two roads, the way so far and a goal
			_art.draw_polyline([x * -150 - y * 30, x * -40 - y * 12, x * 50 - y * 52, x * 150 - y * 40], pale, 7, true)
			_art.draw_polyline([x * -110 + y * 78, x * -40 - y * 12, x * 24 + y * 40, x * 120 + y * 66], pale, 7, true)
			_art.draw_circle(x * -40 - y * 12, 13, pale)
			_art.draw_colored_polygon([x * 120 + y * 62, x * 98 + y * 20, x * 120 + y * 4, x * 142 + y * 20], amber)
			_art.draw_circle(x * 120 + y * 24, 7, ink)
		"daily":
			_art.draw_arc(Vector2.ZERO, 69, -PI * 0.5, PI * 1.24, 80, pale, 10, true)
			_art.draw_polyline([y * -48, Vector2.ZERO, x * 39 + y * 19], amber, 10, true)
			_art.draw_line(y * -88 - x * 20, y * -88 + x * 20, amber, 9)
		"training":
			_art.draw_circle(Vector2.ZERO, 62, pale, false, 7, true)
			_art.draw_circle(Vector2.ZERO, 13, amber)
			for axis: Vector2 in [x, -x, y, -y]:
				_art.draw_line(axis * 39, axis * 86, amber, 8)
		"route", "private":
			var nodes := [Vector2(-126, 40), Vector2(-42, -40), Vector2(42, 40), Vector2(126, -40)]
			if selected == "private":
				nodes = [Vector2(-106, 0), Vector2(106, 0)]
			_art.draw_polyline(nodes, pale, 7, true)
			for pos: Vector2 in nodes:
				_art.draw_circle(pos, 21, ink)
				_art.draw_circle(pos, 21, amber, false, 8, true)
			if selected == "private":
				_art.draw_circle(Vector2.ZERO, 31, ink)
				_art.draw_circle(Vector2.ZERO, 31, pale, false, 8, true)
		"survival", "arena":
			var shield := PackedVector2Array([Vector2(-66, -56), Vector2(0, -76), Vector2(66, -56), Vector2(56, 23), Vector2(0, 78), Vector2(-56, 23), Vector2(-66, -56)])
			_art.draw_polyline(shield, pale, 9, true)
			if selected == "survival":
				_art.draw_line(-x * 31, x * 31, amber, 16)
				_art.draw_line(-y * 31, y * 31, amber, 16)
			else:
				for i in [-1, 0, 1]:
					_art.draw_line(x * i * 19 - y * 26, x * i * 19 + y * 23, amber, 10)
