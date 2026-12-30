class_name CreditsScreen
extends Control
## Credits: CC-BY assets with their required attribution first, then CC0 thanks, other sources, and the Godot notice.
## Content comes from ASSET_LICENSES.md (via CreditsSource), so new rows show up without touching this file.

signal closed

var _built := false
var _scroll: ScrollContainer
var _list: VBoxContainer
var back_button: Button

func _ready() -> void:
	build()

func build() -> void:
	if _built:
		return
	_built = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(960, 720)
	center.add_child(panel)
	if is_inside_tree():
		var fit := func() -> void:
			var vs := get_viewport_rect().size
			panel.custom_minimum_size = Vector2(clampf(vs.x * 0.6, 600.0, 1000.0), clampf(vs.y * 0.8, 440.0, 860.0))
		fit.call()
		get_viewport().size_changed.connect(fit)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var header := UiStyle.masthead("CREDITS", 38)
	var product := UiStyle.heading(UiStyle.PRODUCT_NAME, 24, UiStyle.TEXT_DIM)
	product.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	product.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	product.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(product)
	col.add_child(header)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	col.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	back_button = UiStyle.big_button("BACK", request_close, 50.0)
	back_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(back_button)
	_fill(CreditsSource.load_credits())

func open() -> void:
	build()
	visible = true
	_scroll.scroll_vertical = 0
	if is_inside_tree():
		back_button.grab_focus()
		UiStyle.arrive(self)

func request_close() -> void:
	visible = false
	closed.emit()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true):
		_scroll.scroll_vertical += 80 if event.is_action_pressed(&"ui_down", true) else -80
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (event is InputEventKey and event.pressed and not event.echo
			and (event as InputEventKey).keycode == KEY_ESCAPE):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		request_close()

## All visible text, for tests.
func text_dump() -> String:
	var parts := PackedStringArray()
	for n in _list.get_children():
		if n is Label:
			parts.append((n as Label).text)
	return "\n".join(parts)

func _fill(data: Dictionary) -> void:
	_header("Made with Godot Engine")
	_body("This game uses Godot Engine, available under the following license:", true)
	_body(Engine.get_license_text(), true, 15)
	_header("Assets (CC BY 4.0, attribution required)")
	for e in data.get("cc_by", []):
		_entry(e, true)
	_header("Thanks (CC0, public domain)")
	_body("These assets need no credit. Thank you to their authors anyway.", true)
	for e in data.get("cc0", []):
		_entry(e, false)
	var other: Array = data.get("other", [])
	if not other.is_empty():
		_header("Further sources")
		for e in other:
			_entry(e, false)

func _header(text: String) -> void:
	_list.add_child(Control.new())
	_list.add_child(UiStyle.heading(text, 28))

func _body(text: String, dim := false, size := 0) -> Label:
	var l := UiStyle.label(text, dim, size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(200, 0)
	_list.add_child(l)
	return l

func _entry(e: Dictionary, with_attribution: bool) -> void:
	var name := str(e.get("name", ""))
	var t := str(e.get("title", ""))
	_body(name + ("  -  \"%s\"" % t if t != "" else ""))
	_body("Author: %s\nSource: %s\nLicense: %s" % [e.get("author", ""), e.get("source", ""), e.get("license", "")], true, 18)
	if with_attribution and str(e.get("attribution", "")) != "":
		_body(str(e.attribution), false, 18)
