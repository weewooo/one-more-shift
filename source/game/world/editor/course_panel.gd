extends Control
signal back
signal launch(data: Dictionary)
const Map := preload("res://game/world/editor/course_data.gd")
const T := Map.Tile
const NAMES := ["Erase", "Floor", "Start", "Finish", "Cover", "Target", "Deck +4 m", "Ramp north", "Ramp east", "Ramp south", "Ramp west"]
const ICONS := ["", "", "IN", "OUT", "BOX", "AIM", "+4", "N", "E", "S", "W"]

var cells := []
var history: Array = []
var keys: Array[Button] = []
var tools: Array[Button] = []
var status: Label
var count: Label
var brush: int = T.FLOOR
var undo: Button
var play: Button
var save: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var saved := Map.read_map()
	var draft: Variant = get_tree().get_meta(&"course_draft", {})
	if get_tree().has_meta(&"course_draft"):
		get_tree().remove_meta(&"course_draft")
	cells = draft.cells.duplicate() if Map.issue(draft).is_empty() else saved.get("cells", Map.example())
	var pane := UiStyle.menu_surface(self, Vector2(1150, 835))
	var center := CenterContainer.new()
	pane.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 0, 28))
	center.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 13)
	col.custom_minimum_size.x = 1024
	frame.add_child(col)
	col.add_child(UiStyle.masthead("SOLO   /   LOCAL MAP", 20))
	var top := HBoxContainer.new()
	col.add_child(top)
	top.add_child(UiStyle.heading("MAP BUILDER", 48, UiStyle.TEXT))
	count = UiStyle.heading("", 23)
	count.size_flags_horizontal = SIZE_EXPAND_FILL
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(count)
	col.add_child(UiStyle.label("Choose a piece and place it on the grid. Ramps rise in the named direction. Right-click to erase.", true, 21))
	var work := HBoxContainer.new()
	work.add_theme_constant_override("separation", 28)
	col.add_child(work)
	var grid := GridContainer.new()
	grid.columns = Map.WIDTH
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	work.add_child(grid)
	for i in Map.COUNT:
		var b := Button.new()
		b.custom_minimum_size = Vector2(70, 59)
		b.add_theme_font_override("font", UiStyle.head_font())
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_paint.bind(i))
		b.gui_input.connect(_erase.bind(i))
		b.draw.connect(_marks.bind(i, b))
		keys.append(b)
		grid.add_child(b)
	var rack := VBoxContainer.new()
	rack.size_flags_horizontal = SIZE_EXPAND_FILL
	work.add_child(rack)
	rack.add_child(UiStyle.heading("PIECES", 24))
	var palette := GridContainer.new()
	palette.columns = 2
	palette.add_theme_constant_override("h_separation", 8)
	palette.add_theme_constant_override("v_separation", 8)
	rack.add_child(palette)
	for k in NAMES.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(157, 48)
		b.text = NAMES[k]
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_stylebox_override("pressed", UiStyle.box(UiStyle.ACCENT, UiStyle.ACCENT, 1, 0, 4))
		b.add_theme_color_override("font_pressed_color", UiStyle.INK)
		b.pressed.connect(_choose.bind(k))
		palette.add_child(b)
		tools.append(b)
	undo = UiStyle.big_button("UNDO", _undo, 48)
	undo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	palette.add_child(undo)
	var reset := HBoxContainer.new()
	rack.add_child(reset)
	for item in [["CLEAR", _clear], ["LOAD", _load_saved]]:
		var b := UiStyle.big_button(item[0], item[1], 48)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		reset.add_child(b)
	rack.add_child(UiStyle.label("Empty cells form solid boundaries.", true, 19))
	status = UiStyle.label("", false, 21)
	status.custom_minimum_size.y = 33
	col.add_child(status)
	var actions := HBoxContainer.new()
	col.add_child(actions)
	play = UiStyle.big_button("PLAY MAP", _play)
	save = UiStyle.big_button("SAVE MAP", _save)
	UiStyle.primary(play)
	for b: Button in [UiStyle.big_button("BACK", _back), save, play]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		actions.add_child(b)
	_choose(T.FLOOR)
	_refresh()
	if saved.is_empty() and FileAccess.file_exists(Map.PATH):
		_notice("Map save unreadable. The original file is protected.", true)
	tools[brush].grab_focus()

func _marks(i: int, b: Button) -> void:
	# Ports are drawn directly from the same connectivity rule as the physical walls.
	if cells.size() != Map.COUNT or cells[i] == T.VOID:
		return
	for side in 4:
		if Map.connects(cells, i, side):
			var dir := Vector2(Map.DIRECTIONS[side])
			var edge := b.size * (Vector2.ONE + dir) * 0.5
			b.draw_line(edge, edge - dir * 7, UiStyle.ACCENT, 4)

func _erase(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_paint(i, T.VOID)
		accept_event()

func _paint(i: int, kind := -1) -> void:
	if kind < 0:
		kind = brush
	if cells[i] == kind:
		return
	_push()
	if kind in [T.START, T.FINISH] and cells.has(kind):
		cells[cells.find(kind)] = T.FLOOR
	cells[i] = kind
	_refresh()

func _choose(kind: int) -> void:
	brush = kind
	for i in tools.size():
		tools[i].set_pressed_no_signal(i == kind)

func _push() -> void:
	if history.size() >= 48:
		history.pop_front()
	history.append(cells.duplicate())

func _undo() -> void:
	if not history.is_empty():
		cells = history.pop_back()
		_refresh()

func _clear() -> void:
	_push()
	cells.fill(T.VOID)
	_refresh()

func _load_saved() -> void:
	var data := Map.read_map()
	if data.is_empty():
		_notice("No valid local map found.", true)
		return
	_push()
	cells = data.cells
	_refresh()

func _data() -> Dictionary:
	return {"schema": 1, "cells": cells.duplicate()}

func _notice(message: String, error := false) -> void:
	status.text = message
	status.add_theme_color_override("font_color", UiStyle.DANGER if error else UiStyle.VITAL)

func _refresh() -> void:
	for i in keys.size():
		var kind: int = cells[i]
		var b := keys[i]
		b.text = Map._at(i) if kind == T.VOID else ICONS[kind]
		b.add_theme_font_size_override("font_size", 15 if kind == T.VOID else 22)
		b.add_theme_color_override("font_color", UiStyle.EDGE.lightened(0.23) if kind == T.VOID else UiStyle.TEXT)
		b.tooltip_text = Map._at(i) + "   /   " + ("Empty" if kind == 0 else NAMES[kind])
		b.accessibility_name = b.tooltip_text
		var bg := Color("33474c")
		if kind == T.VOID:
			bg = UiStyle.INK
		elif kind == T.START:
			bg = Color("80521d")
		elif kind == T.FINISH:
			bg = Color("216248")
		elif kind >= T.DECK:
			bg = Color("234e76")
		b.add_theme_stylebox_override("normal", UiStyle.box(bg, UiStyle.EDGE, 1, 0, 2))
		b.add_theme_stylebox_override("hover", UiStyle.box(bg.lightened(0.18), UiStyle.TEXT, 1, 0, 2))
		b.add_theme_stylebox_override("focus", UiStyle.box(Color.TRANSPARENT, UiStyle.ACCENT, 3, 0, 2))
		b.queue_redraw()
	var issue := Map.issue(_data())
	undo.disabled = history.is_empty()
	play.disabled = not issue.is_empty()
	save.disabled = play.disabled
	count.text = "%d / %d PIECES     ·     12 M GRID" % [Map.COUNT - cells.count(0), Map.MAX_TILES]
	_notice("Connected. Reach the green finish square to complete the run." if issue.is_empty() else issue, not issue.is_empty())

func _save() -> void:
	var result := Map.save_map(_data())
	if result == OK:
		_notice("Map saved on this PC.")
	else:
		_notice("Could not save this map. Your previous file was kept.", true)

func _play() -> void:
	var data := _data()
	if Map.issue(data).is_empty():
		launch.emit(data)

func _back() -> void:
	back.emit()
