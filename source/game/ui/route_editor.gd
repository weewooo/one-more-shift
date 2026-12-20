extends Control
## Offline route editor. Only registered IDs and a numeric seed cross the save boundary.
signal closed
signal play_requested(seed_value: int)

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
	var surface := UiStyle.menu_surface(self, Vector2(760, 580))
	var center := CenterContainer.new()
	surface.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 4, 25))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 630
	column.add_theme_constant_override("separation", 13)
	panel.add_child(column)
	column.add_child(UiStyle.heading("ROUTE EDITOR"))
	column.add_child(UiStyle.label("Start in the warehouse. Pick three stops in order.", false, 23))
	column.add_child(UiStyle.label("Connecting rooms and forks are automatic. Endless continues after stop 3.", true, 18))
	var data := _read_route()
	var rooms: Array = data.get("rooms", DEFAULTS)
	var names := PackedStringArray(ChunkLibrary.IDS)
	names.erase("start_room")
	names.sort()
	for i in 3:
		var choice := OptionButton.new()
		choice.custom_minimum_size.y = 48
		choice.fit_to_longest_item = false
		for id in names:
			choice.add_item(id.capitalize())
			choice.set_item_metadata(choice.item_count - 1, id)
		choice.select(names.find(rooms[i]))
		choice.item_selected.connect(_changed)
		_row(column, "STOP  0%d" % (i + 1), choice)
		_choices.append(choice)
	_seed.max_value = 999999
	_seed.value = data.get("seed", 42)
	_seed.value_changed.connect(_changed)
	_row(column, "SEED", _seed)
	_status = UiStyle.label("Saved route loaded." if not data.is_empty() else "Save one route on this PC or play without saving.", true, 19)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 48
	column.add_child(_status)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	var play := UiStyle.big_button("Play route", _submit.bind(true))
	UiStyle.primary(play)
	for b: Button in [UiStyle.big_button("Back", _back), UiStyle.big_button("Save route", _submit.bind(false)), play]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		buttons.add_child(b)
	_choices[0].grab_focus()

func _row(column: VBoxContainer, title: String, field: Control) -> void:
	var line := HBoxContainer.new()
	column.add_child(line)
	var caption := UiStyle.label(title, true, 19)
	caption.custom_minimum_size.x = 126
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(caption)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(field)

static func _read_route() -> Dictionary:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null or file.get_length() > 1024:
		return {}
	var data: Variant = JSON.parse_string(file.get_as_text())
	return data if ChunkGenerator.valid_route(data) else {}

func _changed(_value: Variant) -> void:
	_status.text = "Route changed. Save to replace the route on this PC."

func _submit(play: bool) -> void:
	if _checking:
		return
	_seed.apply()
	var data := {"seed": int(_seed.value), "rooms": []}
	for field in _choices:
		data.rooms.append(field.get_item_metadata(field.selected))
	_checking = true
	_status.text = "Checking connections and clearances…"
	await get_tree().process_frame
	await get_tree().process_frame
	var gen := ChunkGenerator.new(data.seed)
	_checking = false
	if not gen.build_route(data.rooms):
		_status.text = "These rooms cannot connect safely. Change a stop or try a different seed."
		return
	if play:
		get_tree().set_meta(&"custom_route", data)
		play_requested.emit(data.seed)
		queue_free()
	else:
		var result := Storage._replace(PATH, JSON.stringify(data).to_utf8_buffer())
		_status.text = "Route saved on this PC." if result == OK else "Could not save this route. Check free disk space."

func _back() -> void:
	if not _checking:
		closed.emit()
		queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
