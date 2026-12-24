extends Control
## One choice of a list as `<  Medium  >`, or a small switch for Off and On. Click an arrow, or left and right on keyboard
## and controller. No frame and no fill: only the marked row is lit (`loud`).
signal picked(index: int)

var items: PackedStringArray = []
var selected := 0
var shut := {}               ## index -> true: shown but cannot be chosen
var disabled := false
var loud := false            ## its row is marked
var font_size := 22
var wait := 0.0              ## seconds of rest before a choice counts, for changes that ask back
var _over := 0               ## arrow under the mouse: -1, 1 or 0
var _rest := -1.0
var _knob := -1.0            ## shown place of the switch, follows `selected`

func _init(names: Array = [], text_size := 22) -> void:
	items = PackedStringArray(names)
	font_size = text_size
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_exited.connect(func() -> void:
		_over = 0
		queue_redraw())

func is_switch() -> bool:
	return items.size() == 2 and items[0] == "Off"

func show_choice(index: int) -> void:
	if _rest >= 0.0:
		return                   # the player is still choosing
	selected = index
	queue_redraw()

func _pick(index: int) -> void:
	if disabled or shut.has(index) or index == selected:
		return
	selected = index
	Sfx.play(&"ui_click", 0.03)
	queue_redraw()
	if wait > 0.0:
		_rest = wait
	else:
		picked.emit(index)

## The choice counts now.
func settle() -> void:
	if _rest >= 0.0:
		_rest = -1.0
		picked.emit(selected)

func _next(dir: int) -> int:
	var i := selected + dir
	while i >= 0 and i < items.size() and shut.has(i):
		i += dir
	return i if i >= 0 and i < items.size() else -1

func _step(dir: int) -> void:
	var i := _next(dir)
	if i >= 0:
		_pick(i)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var now := 1 if event.position.x > size.x * 0.5 else -1
		if now != _over:
			_over = now
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		grab_focus()
		if is_switch():
			_pick(1 - selected)
		else:
			_step(1 if event.position.x > size.x * 0.5 else -1)
	elif event.is_action_pressed("ui_left", true):
		accept_event()
		_step(-1)
	elif event.is_action_pressed("ui_right", true):
		accept_event()
		_step(1)
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		if _rest >= 0.0:
			settle()
		elif _next(1) >= 0:
			_step(1)
		else:                    # after the last comes the first
			for i in items.size():
				if not shut.has(i):
					_pick(i)
					break

func _process(delta: float) -> void:
	if _rest >= 0.0:
		_rest -= delta
		if _rest < 0.0:
			_rest = 0.0
			settle()
	if is_switch() and _knob != selected:
		_knob = float(selected) if _knob < 0.0 else move_toward(_knob, selected, delta * 9.0)
		queue_redraw()

func _draw() -> void:
	var font := UiStyle.hud_font()
	var tint := UiStyle.ACCENT if loud else UiStyle.TEXT
	if disabled:
		tint = Color(UiStyle.TEXT_DIM, 0.45)
	var mid := size.y * 0.5
	var unit := font_size / 22.0
	var text := items[selected] if selected >= 0 and selected < items.size() else "-"
	var room := size.x - (66.0 if is_switch() else 64.0) * unit
	var px := font_size
	var wide := UiStyle.text_width(text, px, font)
	if wide > room:
		px = maxi(1, floori(px * room / wide))
		wide = UiStyle.text_width(text, px, font)
	var base := mid + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	if is_switch():
		var on := maxf(_knob, 0.0) if _knob >= 0.0 else float(selected)
		var track := Rect2(size.x - 50.0 * unit, mid - 10.0 * unit, 50.0 * unit, 20.0 * unit)
		draw_string(font, Vector2(track.position.x - 14.0 * unit - wide, base).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint if selected == 1 or loud else UiStyle.TEXT_DIM)
		UiStyle.leaning(self, track, Color(UiStyle.TEXT, 0.16))
		UiStyle.leaning(self, Rect2(track.position + Vector2(24.0 * unit * on, 0), Vector2(26.0 * unit, track.size.y)), tint if selected == 1 else Color(UiStyle.TEXT_DIM, 0.75))
		return
	draw_string(font, Vector2(32.0 * unit + (room - wide) * 0.5, base).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	for dir in [-1, 1]:
		var tip := Vector2(size.x - 5.0 * unit if dir == 1 else 5.0 * unit, mid)
		var open := _next(dir) >= 0 and not disabled
		var col := Color(UiStyle.TEXT, 0.12 if not open else (1.0 if _over == dir else (0.75 if loud else 0.35)))
		var back := Vector2(-8.0 * dir, 8.0) * unit
		draw_polyline(PackedVector2Array([tip + back, tip, tip + Vector2(back.x, -back.y)]), col, 2.2 * unit, true)
