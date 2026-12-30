extends Control
## Offline route editor. Only registered IDs and a numeric seed cross the save boundary.
signal closed
signal course_requested
signal play_requested(seed_value: int)
const CoursePanel := preload("res://game/world/editor/course_panel.gd")
var _course: CoursePanel
var _routes: Control
var _builder: Button

const PATH := "user://custom_route.json"
const DEFAULTS := ["atrium_garden", "switchyard", "rooftop_run_a"]
const Storage := preload("res://game/core/safe_config.gd")

var _choices: Array[OptionButton] = []
var _seed := SpinBox.new()
var _status: Label
var _checking := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if theme == null:
		theme = UiStyle.make_theme()
	var shade := ColorRect.new()
	shade.color = Color("081115ea")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var surface := UiStyle.menu_surface(self, Vector2(940, 720))
	_routes = surface
	var center := CenterContainer.new()
	surface.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 4, 30))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 768
	column.add_theme_constant_override("separation", 13)
	panel.add_child(column)
	column.add_child(UiStyle.masthead("SOLO   /   YOUR OWN ROUTE", 21))
	var top := HBoxContainer.new()
	column.add_child(top)
	var heading := UiStyle.heading("ROUTE EDITOR", 52, UiStyle.TEXT)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(heading)
	_builder = UiStyle.big_button("MAP BUILDER", _open_course)
	_builder.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_builder.custom_minimum_size.x = 240
	_builder.tooltip_text = "Place floors, ramps and targets on your own local map."
	top.add_child(_builder)
	column.add_child(UiStyle.label("Leave the warehouse, visit your three stops, then the halls go on without end.", true, 21))
	var data := _read_route()
	var rooms: Array = data.get("rooms", DEFAULTS)
	var names := PackedStringArray(ChunkLibrary.IDS)
	names.erase("start_room")
	names.sort()
	for i in 3:
		var choice := OptionButton.new()
		choice.custom_minimum_size.y = 54
		choice.fit_to_longest_item = false
		choice.tooltip_text = "Choose a room. Connecting rooms and forks are added automatically."
		var popup := choice.get_popup()
		popup.theme = theme.duplicate()
		popup.theme.set_stylebox("panel", "PopupMenu", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 0, 6))
		popup.theme.set_stylebox("hover", "PopupMenu", UiStyle.box(UiStyle.ACCENT, UiStyle.ACCENT, 0, 0, 4))
		popup.theme.set_color("font_hover_color", "PopupMenu", UiStyle.INK)
		popup.theme.set_color("font_color", "PopupMenu", UiStyle.TEXT)
		popup.theme.set_constant("v_separation", "PopupMenu", 8)
		popup.about_to_popup.connect(func() -> void:
			popup.max_size = Vector2i(0, int(get_viewport_rect().size.y * 0.55))
			popup.min_size = Vector2i(int(choice.size.x), 0))
		for id in names:
			choice.add_item(id.capitalize().replace("Elbow R", "Right Turn").replace("Elbow L", "Left Turn"))
			choice.set_item_metadata(choice.item_count - 1, id)
		choice.select(names.find(rooms[i]))
		choice.item_selected.connect(_changed)
		_row(column, "STOP  0%d" % (i + 1), choice, true)
		_choices.append(choice)
	_seed.max_value = 999999
	_seed.value = data.get("seed", 42)
	_seed.custom_minimum_size.y = 52
	_seed.tooltip_text = "Reuse the seed to repeat the generated layout."
	var edit := _seed.get_line_edit()
	edit.accessibility_name = "Route seed"
	edit.select_all_on_focus = true
	edit.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.PANEL_LIGHT, UiStyle.EDGE, 1))
	edit.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, UiStyle.ACCENT, 2))
	_seed.value_changed.connect(_changed)
	_row(column, "SEED", _seed)
	_status = UiStyle.label("", true, 21)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 56
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_status)
	if not data.is_empty():
		_status.text = "Saved route loaded. You can play without saving changes."
	elif FileAccess.file_exists(PATH):
		_feedback("Saved route unavailable. You can play the defaults without overwriting it.", UiStyle.DANGER)
	else:
		_status.text = "Connecting rooms are added automatically. Save one route on this PC."
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	column.add_child(buttons)
	var play := UiStyle.big_button("PLAY ROUTE", _submit.bind(true))
	UiStyle.primary(play)
	var back := UiStyle.big_button("BACK", _back)
	var save := UiStyle.big_button("SAVE ROUTE", _submit.bind(false))
	save.tooltip_text = "Replace the saved route on this PC."
	play.tooltip_text = "Start a custom run without changing your saved route."
	for b: Button in [back, save, play]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		buttons.add_child(b)
	var order: Array[Control] = [_choices[0], _choices[1], _choices[2], edit, back, save, play]
	for i in order.size():
		var c := order[i]
		c.focus_next = c.get_path_to(order[(i + 1) % order.size()])
		c.focus_previous = c.get_path_to(order[i - 1])
		if i >= 4:
			c.focus_neighbor_top = c.get_path_to(edit)
			c.focus_neighbor_bottom = c.get_path_to(order[0])
		else:
			c.focus_neighbor_top = c.focus_previous
			c.focus_neighbor_bottom = c.focus_next if i < 3 else c.get_path_to(play)
	_builder.focus_neighbor_bottom = _builder.get_path_to(_choices[0])
	_builder.focus_previous = _builder.get_path_to(play)
	_builder.focus_next = _builder.get_path_to(_choices[0])
	_choices[0].focus_neighbor_top = _choices[0].get_path_to(_builder)
	_choices[0].focus_previous = _choices[0].get_path_to(_builder)
	play.focus_next = play.get_path_to(_builder)
	if get_tree().has_meta(&"course_reopen"):
		get_tree().remove_meta(&"course_reopen")
		_open_course()
	else:
		_choices[0].grab_focus()

func _open_course() -> void:
	if _checking:
		return
	_routes.hide()
	if _course == null:
		_course = CoursePanel.new()
		_course.name = "CoursePanel"
		_course.back.connect(_close_course)
		_course.launch.connect(_play_course)
		add_child(_course)
	else:
		_course.show()
		_course.tools[_course.brush].grab_focus()

func _close_course() -> void:
	_course.hide()
	_routes.show()
	_builder.grab_focus()

func _play_course(data: Dictionary) -> void:
	var net := get_node_or_null("/root/Net")
	if _checking or (net != null and net.active):
		return
	_checking = true
	get_tree().set_meta(&"course_data", data)
	course_requested.emit()
	queue_free()

func _row(column: VBoxContainer, title: String, field: Control, stop := false) -> void:
	var line := HBoxContainer.new()
	column.add_child(line)
	line.add_theme_constant_override("separation", 18)
	var dot := Control.new()
	dot.custom_minimum_size.x = 24
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_child(dot)
	if stop:
		dot.draw.connect(func() -> void:
			var middle := dot.size * 0.5
			if field != _choices.front():
				dot.draw_line(middle, Vector2(middle.x, -14), UiStyle.EDGE, 3)
			if field != _choices.back():
				dot.draw_line(middle, Vector2(middle.x, dot.size.y), UiStyle.EDGE, 3)
			dot.draw_circle(middle, 10, UiStyle.INK)
			dot.draw_circle(middle, 7, UiStyle.ACCENT, field.has_focus(), -1 if field.has_focus() else 3, true))
		field.focus_entered.connect(dot.queue_redraw)
		field.focus_exited.connect(dot.queue_redraw)
	var caption := UiStyle.heading(title, 24, UiStyle.TEXT)
	caption.custom_minimum_size.x = 116
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(caption)
	field.accessibility_name = title
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(field)

static func _read_route(path := PATH) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 1024:
		return {}
	var reader := JSON.new()
	if reader.parse(file.get_as_text()) != OK:
		return {}
	var data: Variant = reader.data
	if not ChunkGenerator.valid_route(data) or typeof(data.get("schema", 1)) not in [TYPE_INT, TYPE_FLOAT] or data.get("schema", 1) != 1:
		return {}
	return data

static func _save(data: Dictionary) -> Error:
	if not ChunkGenerator.valid_route(data):
		return ERR_INVALID_DATA
	if FileAccess.file_exists(PATH):
		if _read_route().is_empty():
			return ERR_FILE_CORRUPT
		var previous := FileAccess.get_file_as_bytes(PATH)
		if previous.is_empty() or Storage._replace(PATH + ".bak", previous) != OK:
			return ERR_FILE_CANT_WRITE
	return Storage._replace(PATH, JSON.stringify(data).to_utf8_buffer())

func _feedback(message: String, tint: Color) -> void:
	_status.text = message
	_status.add_theme_color_override("font_color", tint)

func _changed(_value: Variant) -> void:
	_feedback("Route changed. Save to replace the route on this PC.", UiStyle.TEXT_DIM)

func _submit(play: bool) -> void:
	if _checking:
		return
	_seed.apply()
	var data := {"schema": 1, "seed": int(_seed.value), "rooms": []}
	for field in _choices:
		data.rooms.append(field.get_item_metadata(field.selected))
	_checking = true
	_feedback("Checking connections and clearances…", UiStyle.ACCENT)
	await get_tree().process_frame
	await get_tree().process_frame
	var gen := ChunkGenerator.new(data.seed)
	_checking = false
	if not gen.build_route(data.rooms):
		_feedback("These rooms cannot connect safely. Change a stop or try another seed.", UiStyle.DANGER)
		return
	if play:
		get_tree().set_meta(&"custom_route", data)
		play_requested.emit(data.seed)
		queue_free()
	else:
		var result := _save(data)
		if result == OK:
			_feedback("Route saved on this PC.", UiStyle.VITAL)
		elif result == ERR_FILE_CORRUPT:
			_feedback("Existing save could not be read. Kept the original file. Play without saving.", UiStyle.DANGER)
		else:
			_feedback("Could not save the route. Check free disk space and file permissions.", UiStyle.DANGER)

func _back() -> void:
	if _course != null and _course.visible:
		_close_course()
		return
	if not _checking:
		closed.emit()
		queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_back()
