extends Control
## Base of a full page in the chosen look (docs/STYLE_UI.md): big words left of the leaning edge, one column of rows right
## of it, one amber bar that slides to the marked row. Built again for every window size, so text is set at its real size.
## A page overrides _fill() and places everything with put(). Measures are pixels of a 1280 x 720 page.
const WIDE := 640.0

var k := 1.0                   ## window pixels per page pixel
var side := 90.0               ## left edge of the left part
var col := 550.0               ## left edge of the right column
var content: Control
var help: Label                ## what the marked row does
var cursor: Control
var marked: Control
var _built := Vector2.ZERO

## One line to press: name on the left, value on the right. `strong` rows are the decision of the page.
class Row extends Button:
	var title := ""
	var value := ""
	var strong := false
	var loud := false
	var k := 1.0
	var tone := Color.TRANSPARENT      ## colour of the value, when it is not the usual one
	func _init() -> void:
		flat = true
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
	func say(name_text: String, value_text := "") -> void:
		if title != name_text or value != value_text:
			title = name_text
			value = value_text
			accessibility_name = title + ("" if value.is_empty() else ", " + value)
			queue_redraw()
	func _draw() -> void:
		var font := UiStyle.head_font() if strong else UiStyle.body_font()
		var fs := roundi((36 if strong else 23) * k)
		var tint := Color(UiStyle.TEXT_DIM, 0.38) if disabled else (Color.WHITE if loud else (UiStyle.TEXT if strong else UiStyle.TEXT_DIM))
		var base := roundf(size.y * 0.5 + fs * (0.36 if strong else 0.34))
		draw_string(font, Vector2(roundf(26 * k), base), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tint)
		if not value.is_empty():
			var vs := roundi(22 * k)
			var left := 26 * k + font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20 * k
			var shown := tone if tone.a > 0.0 else (UiStyle.ACCENT if loud and not disabled else UiStyle.TEXT)
			draw_string(UiStyle.hud_font(), Vector2(left, roundf(size.y * 0.5 + vs * 0.34)), value, HORIZONTAL_ALIGNMENT_RIGHT, size.x - left, vs, shown)

func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(func() -> void: _fit.call_deferred())
	_fit()

func px(v: float) -> int:
	return maxi(1, roundi(v * k))

func _fit() -> void:
	if is_inside_tree() and get_viewport_rect().size != _built:
		rebuild()

## Everything new, the focus stays on the control with the same name.
func rebuild() -> void:
	_built = get_viewport_rect().size
	k = maxf(0.3, minf(_built.x / 1280.0, _built.y / 720.0))
	var w := _built.x / k
	side = maxf(90.0, (w - 1500.0) * 0.5)
	col = w - side - WIDE
	var had := get_viewport().gui_get_focus_owner()
	var focus := had.name if had != null and content != null and content.is_ancestor_of(had) else &""
	if content != null:
		content.hide()
		content.queue_free()
		content.name = "Old"
	marked = null
	content = Control.new()
	content.name = "Content"
	content.theme = _page_theme()
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(content)
	move_child(content, 0)
	content.add_child(UiStyle.backdrop(col - 102.0))
	help = UiStyle.label("", true, px(19))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(help, col, 592, WIDE, 56)
	cursor = Control.new()
	cursor.mouse_filter = MOUSE_FILTER_IGNORE
	cursor.hide()
	put(cursor, 0, 0, 14, 26)
	cursor.draw.connect(func() -> void: UiStyle.leaning(cursor, Rect2(Vector2.ZERO, cursor.size), UiStyle.ACCENT))
	_fill()
	if not focus.is_empty():
		var again := content.find_child(focus, true, false) as Control
		if again != null and again.is_visible_in_tree() and again.focus_mode != FOCUS_NONE:
			again.grab_focus()

func _fill() -> void:
	pass

func _page_theme() -> Theme:
	var t := UiStyle.make_theme()
	t.default_font_size = px(21)
	var none := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(state, "Button", none)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(UiStyle.TEXT_DIM, 0.38))
	return t

func put(c: Control, x: float, y: float, w: float, h: float) -> Control:
	content.add_child(c)
	c.position = (Vector2(x, y) * k).round()
	c.size = (Vector2(w, h) * k).round()
	if c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF:
		c.set_deferred(&"size", c.size.min((Vector2(w, h) * k).round()))     # it asked for one word per line before it knew its width
	return c

func masthead(text: String) -> void:
	put(UiStyle.masthead(text, px(24)), side, 60, 300, 34)

## A small name above a group of rows.
func section(text: String, y: float) -> void:
	var l := UiStyle.heading(text, px(17), UiStyle.TEXT_DIM)
	put(l, col, y, WIDE, 24)

## Large words left of the edge. Longer ones wrap.
func headline(text: String, y := 140.0) -> Label:
	var l := UiStyle.heading(text, px(64), UiStyle.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", px(-8))
	put(l, side, y, col - side - 80, 300)
	return l

func sentence(text: String, y: float, h := 60.0) -> Label:
	var l := UiStyle.label(text, false, px(23))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	put(l, col, y, WIDE, h)
	return l

## A quiet word to press, lower left. It gets the bar like a row.
func word(id: String, text: String, press: Callable, x: float, w := 240.0) -> Button:
	var b := Button.new()
	b.name = id
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", UiStyle.head_font())
	b.add_theme_font_size_override("font_size", px(20))
	b.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	b.pressed.connect(press)
	put(b, x, 668, w, 34)
	_marks(b, "")
	return b

func row(id: String, title: String, value: String, press: Callable, y: float, tell := "", strong := false) -> Row:
	var r := Row.new()
	r.name = id
	r.k = k
	r.strong = strong
	r.say(title, value)
	r.pressed.connect(press)
	put(r, col - 26, y, WIDE + 26, 62 if strong else 50)
	_marks(r, tell)
	return r

## Hover and focus mark alike.
func _marks(b: Button, tell: String) -> void:
	b.set_meta(&"tell", tell)
	b.mouse_entered.connect(func() -> void:
		if b.focus_mode != FOCUS_NONE and not b.disabled:
			b.grab_focus())
	b.focus_entered.connect(mark.bind(b))

func mark(b: Control) -> void:
	if is_instance_valid(marked) and marked is Row:
		marked.loud = false
		marked.queue_redraw()
	marked = b
	if b is Row:
		b.loud = true
		b.queue_redraw()
	help.text = str(b.get_meta(&"tell", ""))

## The bar slides within a column and jumps between the left and the right part.
func _process(delta: float) -> void:
	if cursor == null:
		return
	var on := is_instance_valid(marked) and marked.is_visible_in_tree() and marked.has_focus()
	if on:
		var inset := 0.0 if marked is Row else -26.0 * k
		var goal := marked.global_position + Vector2(inset, (marked.size.y - cursor.size.y) * 0.5)
		var near := cursor.visible and absf(cursor.global_position.x - goal.x) < 2.0
		cursor.global_position = Vector2(goal.x, lerpf(cursor.global_position.y, goal.y, 1.0 - exp(-32.0 * delta)) if near else goal.y)
	cursor.visible = on
