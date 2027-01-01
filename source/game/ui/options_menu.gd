class_name OptionsMenu
extends Control
## Options (look: docs/STYLE_UI.md): five groups, one column of calm rows over the blurred game, one line about the marked row at the bottom. The
## rows people use most come first, the rest waits behind "Advanced". Every change counts at once and is saved. Display changes
## (mode, monitor, resolution) are applied unsaved, then confirmed or undone after REVERT_SECONDS.
## Sizes are pixels of a 1280 x 720 page times `_k`, so text is as sharp and as large on every screen.

signal closed

const REVERT_SECONDS := 10.0
const Choice := preload("res://game/ui/option_choice.gd")
const GROUPS: Array[String] = ["Game", "Picture", "Sound", "Controls", "Keys"]
const GROUP_HELP := {
	"Game": "Difficulty, crosshair, HUD and gore.",
	"Picture": "Quality, brightness, window and frame rate. Start with Quality, it sets everything else.",
	"Sound": "Volume of everything you hear.",
	"Controls": "Mouse, controller and what a key press does.",
	"Keys": "Choose a slot, then press the new key or button. A key that is already used swaps places. Delete clears a spare key. Esc or Start cancels.",
}
## Slow to cheap: what each level of the quality bar stands for.
const QUALITY: Array[int] = [6, 0, 1, 2, 4, 5, 3]
const GREY_STEPS := [0.0, 0.035, 0.075, 0.15, 0.3, 0.5, 0.75, 0.93, 1.0]
const PRIVACY := "Each session checks public releases on GitHub once in the background. GitHub receives your IP address. This request sends no saved progress or player name.\n\nPrivate matches use an invite code. The lobby and connection services receive network addresses. Your partner sees your display name and may see your IP address over a direct connection. Share codes only with trusted players.\n\nSolo modes work offline. Settings, custom routes and progress are stored on this PC."
const BIND_NAMES := {&"combat_roll": "Roll and reload", &"grapple": "Hook (pull / swing)", &"weapon_pickup": "Swap weapon", &"ads": "Aim down sights", &"grenade": "Throw grenade", &"weapon_prev": "Previous weapon", &"weapon_next": "Next weapon", &"stats_board": "Statistics (hold)"}
const BIND_HELP := {&"combat_roll": "Roll in your movement direction and reload from reserves. Ready again in 6 seconds.",
	&"grenade": "Throw a grenade in the direction you aim. Ready again in 12 seconds."}

var group := "Game"
var rows := {}                   ## setting key -> {row, group, more, sync, control}
var preview: CrosshairPreview
var _k := 1.0
var _w := 1280.0
var _h := 720.0
var _built := Vector2.ZERO       ## screen size the page was built for
var _content: Control            ## everything except the dialogs
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tabs := {}                  ## group -> Button
var _more := {}                  ## group -> bool, opened
var _more_box: VBoxContainer
var _target: VBoxContainer       ## where new rows go
var _in_more := false
var _marked: PanelContainer
var _cursor: Control             ## the leaning amber bar that slides to the marked row
var _desc: Label
var _extra := {}                 ## "crosshair", "grey" -> Control in the side panel
var _reset: Button
var _status: Label
var _bind_buttons := {}          ## "action:slot" -> Button
var _listening := ""             ## "action:slot" while waiting for input
var _pending_pad := ""
var _waiting_for_release := false
var _confirm: Control
var _confirm_label: Label
var _confirm_left := 0.0
var _pending_old := {}           ## key -> previous value, set while a confirm is pending
var _visit := {}
var _undo_pending := false
var _next_refresh := 0
var _refresh_label: Label
var _credits: Control
var _reading: Control            ## open text page
var _save_warning: Control
var _retry: Button
var _close_after_save := false
var _save_in := -1.0             ## seconds until a moved slider is written

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _ready() -> void:
	resized.connect(func() -> void:
		if visible:
			_fit.call_deferred())
	GameSettings.changed.connect(_sync)

func _px(v: float) -> int:
	return maxi(1, roundi(v * _k))

# ---------------------------------------------------------------- the page

## Builds the page for this screen size. A resize while a dialog is open keeps the dialog.
func _fit() -> void:
	var now := get_viewport_rect().size
	if now == _built or not is_inside_tree():
		return
	var asking := _confirm != null and _confirm.visible
	var failed := _save_warning != null and _save_warning.visible
	_built = now
	_k = maxf(0.3, minf(now.x / 1280.0, now.y / 720.0))
	_w = now.x / _k
	_h = now.y / _k
	if _content != null:
		for old: Control in [_content, _confirm, _save_warning]:
			old.hide()
			old.queue_free()
	_build()
	_build_confirm()
	_build_save_warning()
	if _credits != null:
		move_child(_credits, -1)
	show_group(group)
	if asking:
		_show_confirm()
	elif failed:
		_content.hide()
		_save_warning.show()
		_retry.grab_focus()

func _page_theme() -> Theme:
	var t := UiStyle.make_theme()
	t.default_font_size = _px(21)
	for c in ["ColorPickerButton", "Button"]:
		for state in ["normal", "hover", "pressed", "disabled"]:
			t.set_stylebox(state, c, UiStyle.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, _px(4)))
		var under := UiStyle.box(Color(0, 0, 0, 0), UiStyle.ACCENT, 0, 0, _px(4))
		under.border_width_bottom = _px(2)
		t.set_stylebox("focus", c, under)
		t.set_color("font_hover_color", c, UiStyle.ACCENT)
		t.set_color("font_focus_color", c, UiStyle.ACCENT)
	var none := StyleBoxEmpty.new()
	none.content_margin_top = _px(1.5)
	none.content_margin_bottom = _px(1.5)
	for part in ["slider", "grabber_area", "grabber_area_highlight"]:
		t.set_stylebox(part, "HSlider", none)
	var empty := ImageTexture.create_from_image(Image.create_empty(_px(8), _px(20), false, Image.FORMAT_RGBA8))
	for part in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(part, "HSlider", empty)          # drawn by _paint_slider
	t.set_stylebox("scroll", "VScrollBar", UiStyle.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, _px(1.5)))
	t.set_stylebox("grabber", "VScrollBar", UiStyle.box(Color(UiStyle.TEXT, 0.22), Color(0, 0, 0, 0), 0, 0, 0))
	return t

## Everything stands on fixed places of the 1280 x 720 page.
func _put(c: Control, x: float, y: float, w: float, h: float) -> void:
	_content.add_child(c)
	c.position = (Vector2(x, y) * _k).round()
	c.size = (Vector2(w, h) * _k).round()

func _build() -> void:
	_content = Control.new()
	_content.theme = _page_theme()
	_content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_content)
	var side := maxf(90.0, (_w - 1500.0) * 0.5)
	var x := _w - side - 640.0
	_content.add_child(UiStyle.backdrop(x - 102.0))
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", _px(6))
	_tabs.clear()
	for title in GROUPS:
		var b := Button.new()
		b.name = "Group" + title
		b.text = title.to_upper()
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", UiStyle.head_font())
		b.pressed.connect(show_group.bind(title))
		b.focus_entered.connect(func() -> void:
			if group != title:
				show_group(title))
		names.add_child(b)
		_tabs[title] = b
	_status = UiStyle.label("", false, _px(19))
	_status.clip_text = true
	_status.add_theme_color_override("font_color", UiStyle.ACCENT)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_desc = UiStyle.label("", true, _px(19))
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var back := _word("BACK", request_close)
	back.name = "Back"
	_reset = _word("RESET THIS GROUP", reset_group)
	_reset.name = "ResetGroup"
	var undo := _word("UNDO CHANGES", _revert_visit)
	undo.name = "RevertChanges"
	preview = CrosshairPreview.new()
	preview.custom_minimum_size = Vector2.ZERO
	var strip := _grey_strip()
	_extra = {"crosshair": preview, "grey": strip}
	_put(UiStyle.masthead("OPTIONS", _px(24)), side, 60, 300, 34)
	_put(names, side - 4, 140, 330, 380)
	_put(_scroll, x - 26, 64, 666, 500)       # ten whole rows
	_put(_desc, x, 592, 640, 56)
	_put(back, side - 4, 668, 90, 34)
	_put(_reset, x - 4, 668, 190, 34)
	_put(undo, x + 206, 668, 170, 34)
	_put(_status, x + 386, 670, 254, 30)
	_put(preview, side, 540, 220, 100)
	_put(strip, side, 565, 220, 50)
	back.focus_neighbor_top = back.get_path_to(_tabs[GROUPS[-1]])
	for pair: Array in [[_reset, "Puts every setting of this group back to its default. The other groups stay as they are."],
			[undo, "Puts everything back to how it was when you opened the options, keys included."]]:
		var tell := _explain.bind(pair[1])
		pair[0].focus_entered.connect(tell)
		pair[0].mouse_entered.connect(tell)
	_cursor = Control.new()
	_cursor.mouse_filter = MOUSE_FILTER_IGNORE
	_put(_cursor, 0, 0, 14, 26)
	_cursor.draw.connect(func() -> void: UiStyle.leaning(_cursor, Rect2(Vector2.ZERO, _cursor.size), UiStyle.ACCENT))

## A quiet button: only a word.
func _word(text: String, press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", UiStyle.head_font())
	b.add_theme_font_size_override("font_size", _px(20))
	b.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	b.pressed.connect(press)
	return b

func _explain(text: String, extra := "") -> void:
	_desc.text = text
	for id in _extra:
		_extra[id].visible = id == extra
	if extra == "grey":
		_paint_strip()

func show_group(title: String) -> void:
	if not _listening.is_empty():
		_stop_listening()
	group = title
	_status.text = ""
	rows.clear()
	_bind_buttons.clear()
	_refresh_label = null
	_marked = null
	if _list != null:
		_list.hide()
		_list.queue_free()
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 0)
	_scroll.add_child(_list)
	_scroll.scroll_vertical = 0
	_target = _list
	_in_more = false
	_more_box = null
	call("_build_" + title.to_lower())
	for id: String in _tabs:
		var on := id == title
		var b: Button = _tabs[id]
		b.add_theme_color_override("font_color", UiStyle.TEXT if on else Color(UiStyle.TEXT_DIM, 0.62))
		b.add_theme_font_size_override("font_size", _px(64 if on else 38))
	_list.modulate.a = 0.0
	_list.create_tween().tween_property(_list, "modulate:a", 1.0, 0.12)
	var first: Control = rows.values()[0].control if not rows.is_empty() else _bind_buttons.values()[0]
	for id: String in _tabs:      # up from the first row leads back to the groups, sliders keep left and right
		_tabs[id].focus_neighbor_right = _tabs[id].get_path_to(first)
	first.focus_neighbor_top = first.get_path_to(_tabs[title])
	_explain(GROUP_HELP[title])

## Settings that few people touch. They open below this row.
func _more_settings() -> void:
	var b := Button.new()
	b.text = "Show"
	_row("Advanced", b, "Settings you rarely need. The game runs well without touching them.")
	b.name = "MoreSettings"
	_more_box = VBoxContainer.new()
	_more_box.add_theme_constant_override("separation", 0)
	_more_box.visible = _more.get(group, false)
	_list.add_child(_more_box)
	_target = _more_box
	_in_more = true
	b.text = "Hide" if _more_box.visible else "Show"
	b.pressed.connect(func() -> void:
		_more_box.visible = not _more_box.visible
		_more[group] = _more_box.visible
		b.text = "Hide" if _more_box.visible else "Show")

# ---------------------------------------------------------------- rows

func _section(text: String) -> void:
	var s := UiStyle.heading(text, _px(17), Color(UiStyle.TEXT_DIM, 0.7))
	s.custom_minimum_size.y = _px(50)
	s.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = _px(26)
	pad.content_margin_bottom = _px(6)
	s.add_theme_stylebox_override("normal", pad)
	_target.add_child(s)

## Only words and values: the marked row is white and amber, the others step back.
func _look(row: PanelContainer, on: bool) -> void:
	for c: Node in row.find_children("*", "", true, false):
		if c is Choice:
			c.loud = on
			c.queue_redraw()
		elif c is HSlider:
			c.set_meta(&"loud", on)
			c.queue_redraw()
		elif c is Label:
			c.add_theme_color_override("font_color", (UiStyle.ACCENT if c.has_meta(&"value") else Color.WHITE) if on else (UiStyle.TEXT if c.has_meta(&"value") else UiStyle.TEXT_DIM))

func _mark(row: PanelContainer, help: String, extra: String) -> void:
	if _marked != row:
		if is_instance_valid(_marked):
			_look(_marked, false)
		_marked = row
		_look(row, true)
	_explain(help, extra)

func _new_row() -> PanelContainer:
	var row := PanelContainer.new()
	row.custom_minimum_size.y = _px(50)
	var box := StyleBoxEmpty.new()
	box.content_margin_left = _px(26)
	box.content_margin_right = _px(14)
	row.add_theme_stylebox_override("panel", box)
	return row

## Name on the left, value on the right. Only the marked row is explained.
func _row(title: String, control: Control, help := "", extra := "") -> PanelContainer:
	var row := _new_row()
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", _px(16))
	row.add_child(box)
	var label := UiStyle.label(title, true, _px(23))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = SIZE_FILL
	label.clip_text = true
	label.mouse_filter = MOUSE_FILTER_PASS
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_child(label)
	control.custom_minimum_size = Vector2(_px(290), _px(40))
	control.size_flags_vertical = SIZE_SHRINK_CENTER
	control.accessibility_name = title
	control.accessibility_description = help
	if control is Button:
		control.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		control.add_theme_font_override("font", UiStyle.hud_font())
		control.add_theme_font_size_override("font_size", _px(22))
	box.add_child(control)
	var mark := _mark.bind(row, help, extra)
	row.mouse_entered.connect(mark)
	for c: Control in [control] + control.find_children("*", "Control", true, false):
		c.mouse_entered.connect(mark)
		if c.focus_mode != FOCUS_NONE:
			c.accessibility_name = title
			c.focus_entered.connect(mark)
	_target.add_child(row)
	return row

## A thin line with a leaning mark, in the colours of the row.
func _paint_slider(s: HSlider) -> void:
	var on: bool = s.get_meta(&"loud", false)
	var grip := 8.0 * _k
	var x := grip * 0.5 + (s.size.x - grip) * s.ratio
	var mid := s.size.y * 0.5
	s.draw_line(Vector2(0, mid), Vector2(s.size.x, mid), Color(UiStyle.TEXT, 0.2), 2.0 * _k)
	s.draw_line(Vector2(0, mid), Vector2(x, mid), UiStyle.ACCENT if on else Color(UiStyle.TEXT, 0.7), 2.0 * _k)
	var h := 9.0 * _k
	s.draw_colored_polygon(PackedVector2Array([Vector2(x - 5.5 * _k, mid + h), Vector2(x - 0.5 * _k, mid + h), Vector2(x + 5.5 * _k, mid - h), Vector2(x + 0.5 * _k, mid - h)]),
			Color.WHITE if on else UiStyle.TEXT)

func _keep(key: StringName, row: Control, control: Control, sync: Callable) -> void:
	rows[key] = {"row": row, "group": group, "more": _in_more, "sync": sync, "control": control}

func _sync(key: StringName) -> void:
	if not visible or _content == null:
		return
	if rows.has(key):
		rows[key].sync.call()
	if String(key).begins_with("difficulty_") and rows.has(&"difficulty"):
		rows[&"difficulty"].sync.call()

## Unavailable effects keep their saved value, the row says why it is grey.
func _grey_reason(key: StringName, help: String) -> String:
	if not DisplayApplier.unavailable(key):
		return help
	return "The light renderer has no such effect. Your saved setting is kept." if DisplayApplier.mobile() else "Unavailable in Compatibility mode. Your saved setting is kept."

func _segments(title: String, key: StringName, items: Array, help := "", extra := "") -> Choice:
	var s := Choice.new(items, _px(22))
	s.disabled = DisplayApplier.unavailable(key)
	var sync := func() -> void: s.show_choice(clampi(int(GameSettings.get_value(key)), 0, items.size() - 1))
	sync.call()
	s.picked.connect(func(i: int) -> void:
		GameSettings.set_value(key, i == 1 if GameSettings.DEFAULTS[key] is bool else i))
	_keep(key, _row(title, s, _grey_reason(key, help), extra), s, sync)
	return s

func _toggle(title: String, key: StringName, help := "", extra := "") -> Choice:
	return _segments(title, key, ["Off", "On"], help, extra)

## `show` turns the value into text: "pct" for a share, otherwise a format string.
func _slider(title: String, key: StringName, step := 0.01, show := "pct", help := "", extra := "") -> HSlider:
	var r: Vector2 = GameSettings.RANGES[key]
	var s := HSlider.new()
	s.min_value = r.x
	s.max_value = r.y
	s.step = step
	s.draw.connect(_paint_slider.bind(s))
	s.scrollable = false          # the wheel scrolls the page, it must not turn a setting on the way
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.size_flags_vertical = SIZE_FILL
	var value := UiStyle.label("", false, _px(22))
	value.set_meta(&"value", true)
	value.add_theme_font_override("font", UiStyle.hud_font())
	value.custom_minimum_size.x = _px(74)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.size_flags_vertical = SIZE_FILL
	var sync := func() -> void:
		var v := float(GameSettings.get_value(key))
		s.set_value_no_signal(v)
		value.text = "%d %%" % roundi(v * 100.0) if show == "pct" else show % v
	sync.call()
	s.value_changed.connect(func(v: float) -> void:
		GameSettings.set_value(key, v, false)
		sync.call()
		_save_in = 0.4)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", _px(8))
	box.add_child(s)
	box.add_child(value)
	_keep(key, _row(title, box, help, extra), s, sync)
	return s

## For lists whose values are not simply 0, 1, 2. `choose` is for changes that ask back: they count after a short rest.
func _list_of(title: String, key: StringName, items: Array, values: Array, help := "", choose := Callable(), extra := "") -> Choice:
	var o := Choice.new(items, _px(22))
	o.disabled = DisplayApplier.unavailable(key)
	var sync := func() -> void: o.show_choice(values.find(GameSettings.get_value(key)))
	sync.call()
	o.wait = 0.9 if choose.is_valid() else 0.0
	o.picked.connect(func(i: int) -> void:
		if choose.is_valid():
			choose.call(key, values[i])
		else:
			GameSettings.set_value(key, values[i]))
	_keep(key, _row(title, o, _grey_reason(key, help), extra), o, sync)
	return o

func _action(title: String, button: String, press: Callable, help := "") -> Button:
	var b := Button.new()
	b.text = button
	b.pressed.connect(press)
	_row(title, b, help)
	return b

# ---------------------------------------------------------------- Game

func _build_game() -> void:
	var level := Choice.new(GameSettings.DIFFICULTY_NAMES, _px(22))
	level.name = "DifficultyPreset"
	level.shut[3] = true
	var read := func() -> void: level.show_choice(GameSettings.difficulty_preset())
	read.call()
	level.picked.connect(func(id: int) -> void: GameSettings.apply_difficulty(id))
	_keep(&"difficulty", _row("Difficulty", level, "Only Standard for the whole run counts for the leaderboard. Daily Push is always Standard. Single values: see Advanced."), level, read)
	_section("CROSSHAIR")
	_list_of("Crosshair", &"crosshair_style", CrosshairPainter.STYLE_NAMES, range(CrosshairPainter.STYLE_NAMES.size()), "Off hides the hip-fire crosshair. Scopes and hitmarkers keep their own settings.", Callable(), "crosshair")
	var colour := ColorPickerButton.new()
	colour.edit_alpha = false
	var tint := func() -> void: colour.color = Color(GameSettings.get_value(&"crosshair_color"), 1.0)
	tint.call()
	colour.color_changed.connect(func(c: Color) -> void:
		GameSettings.set_value(&"crosshair_color", c, false)
		_save_in = 0.4)
	_keep(&"crosshair_color", _row("Crosshair colour", colour, "Colour of the crosshair.", "crosshair"), colour, tint)
	colour.custom_minimum_size = Vector2(_px(90), _px(26))
	_slider("Crosshair size", &"crosshair_size", 1.0, "%.0f", "Length of each arm, or the radius of the circle.", "crosshair")
	_section("HUD")
	_slider("HUD size", &"hud_scale", 0.05, "pct", "Size of health, ammo and the pop-up texts.")
	_toggle("Zombie minimap", &"zombie_minimap", "Small map in the top-left corner in Zombie: zones, doors, zombies and your friend.")
	_toggle("FPS counter", &"fps_counter", "Small frame-rate readout in the top-left corner.")
	_section("GORE AND VISION")
	var gore := _slider("Gore", &"gore", 0.01, "pct", "Blood, impact effects and dismemberment. 0 % turns all gore off.")
	var pro := _toggle("Gore Pro Max", &"gore_pro_max", "Extra spray and trails while Gore is at 75 % or more. Only on your screen, damage stays the same.")
	pro.name = "GoreProMax"
	var tell := func(_v: Variant = null) -> void:
		pro.items[1] = "On" if gore.value >= 0.75 or pro.selected == 0 else "On, needs 75 % gore"
		pro.queue_redraw()
	gore.value_changed.connect(tell)
	pro.picked.connect(tell)
	tell.call()
	_toggle("Flash reduction", &"flash_reduction", "Removes the low-health pulse and tones down bright flashes.")
	_segments("Colour-blind filter", &"colorblind", ["Off", "Green", "Red", "Blue"], "Shifts game colours so that they stay apart. Green: deuteranopia. Red: protanopia. Blue: tritanopia.")
	_section("ABOUT")
	_action("Credits and licences", "Open", open_credits, "Authors and licences of the third-party art, audio and fonts. " + UiStyle.PRODUCT_NAME + " is made with Godot Engine.")
	_action("Network and privacy", "Read", _show_privacy, "What the game sends and to whom.")
	_more_settings()
	_section("DIFFICULTY IN DETAIL")
	for line: Array in [["Number of enemies", &"difficulty_density", "Number of enemies per encounter."], ["Enemy accuracy", &"difficulty_accuracy", "How precisely enemies aim."],
			["Enemy speed", &"difficulty_speed", "How fast enemies close the distance."], ["Enemy aggression", &"difficulty_aggression", "How quickly enemies press the attack."],
			["Damage you take", &"difficulty_damage", "Amount of incoming damage."], ["Health regeneration", &"difficulty_regen", "How fast health returns after avoiding damage."],
			["Ammo supply", &"difficulty_ammo", "How much ammunition you recover."]]:
		_slider(line[0], line[1], 0.05, "pct", line[2] + " Any change makes the difficulty Custom.")
	_section("ON SCREEN")
	_toggle("Kill feed", &"kill_feed", "List of recent kills in the top-right corner.")
	_toggle("Damage direction", &"damage_indicator", "Red arcs around the crosshair that point to whoever hit you.")
	_toggle("Hints", &"hints", "Short tips for hook, kick, grenades, barrels and glass, each shown once in the first hall.")
	_section("HELP WHILE PLAYING")
	var steps := ["Off", "Low", "Normal", "High"]
	_segments("Hazard magnet", &"hazard_magnet", steps, "Kicked and hooked enemies curve into nearby hazards.").name = "HazardMagnet"
	_segments("Hook assist", &"hook_assist", steps, "The hook grabs what you narrowly missed.").name = "HookAssist"
	_action("Seen hints", "Show again", func() -> void:
		GameSettings.set_value(&"hints_seen", 0)
		_status.text = "Hints will show again.", "Forgets which hints you have already seen.")
	_section("CROSSHAIR AND HITMARKER IN DETAIL")
	_slider("Gap", &"crosshair_gap", 1.0, "%.0f", "Empty space around the centre.", "crosshair")
	_slider("Thickness", &"crosshair_thickness", 1.0, "%.0f", "Line thickness in pixels.", "crosshair")
	_slider("Opacity", &"crosshair_opacity", 0.01, "pct", "How solid the crosshair is.", "crosshair")
	_toggle("Outline", &"crosshair_outline", "Dark outline so the crosshair stays readable on any background.", "crosshair")
	_toggle("Hitmarker", &"hitmarker", "Shows an X when you hit, even with the crosshair off.")
	_slider("Hitmarker size", &"hitmarker_size", 0.05, "pct", "Scale of the hitmarker.")
	_slider("Hitmarker opacity", &"hitmarker_opacity", 0.01, "pct", "How solid the hitmarker is.")
	_toggle("Coloured hitmarkers", &"hitmarker_kill_color", "Orange for headshots, red for kills. Off keeps every hitmarker white.")
	_section("YOUR FRIEND")
	_toggle("Name tag", &"name_tags", "Name above your friend and an arrow when they are off-screen. The revive marker always shows.")
	_slider("Name tag size", &"name_tag_size", 0.05, "pct", "Size of the name tag, the arrow and the revive marker.")

# ---------------------------------------------------------------- Picture

func _build_picture() -> void:
	if GameSettings.laptop_session():
		_section("LAPTOP SESSION   /   Picture changes last until you quit.")
	var names := QUALITY.map(func(id: int) -> String: return GameSettings.PRESET_NAMES[id])
	var bar := Choice.new(names, _px(22))
	bar.name = "GraphicsPreset"
	bar.shut[QUALITY.find(GameSettings.CUSTOM_PRESET)] = true
	var read := func() -> void: bar.show_choice(QUALITY.find(int(GameSettings.get_value(&"gfx_preset"))))
	read.call()
	bar.picked.connect(func(i: int) -> void: GameSettings.apply_preset(QUALITY[i]))
	_keep(&"gfx_preset", _row("Quality", bar, "Sets all details at once. Laptop: without a graphics card. Low to Ultra: more beautiful, slower. Competitive: most frames."), bar, read)
	_slider("Field of view", &"fov", 1.0, "%.0f°", "How much you see to the sides. Higher sees more but makes distant targets smaller.")
	_slider("Motion effects", &"motion_scale", 0.01, "pct", "Strength of head bob, camera tilt, screen shake and FOV kick together. 0 % turns them all off.")
	_toggle("Freeze on kill and death", &"kill_freeze", "The picture stands still for a moment when you die, and so does whoever you hit in the head, kick or shoot last.")
	_slider("Brightness", &"gfx_brightness", 0.01, "%+.2f", "The two brightest patches should still look different. Needs post-processing, see Advanced.", "grey").value_changed.connect(_paint_strip)
	_section("SCREEN")
	_list_of("Window", &"window_mode", ["Window", "Borderless", "Fullscreen"], [0, 1, 2], "Window or full screen. You get 10 seconds to confirm, otherwise it goes back.", _risky)
	var resolutions: Array = Array(DisplayApplier.resolutions(int(GameSettings.get_value(&"monitor"))))
	var current: Vector2i = GameSettings.get_value(&"resolution")
	if not current in resolutions:
		resolutions.append(current)
	_list_of("Resolution", &"resolution", resolutions.map(func(r: Vector2i) -> String: return "%d x %d" % [r.x, r.y]), resolutions, "Sharpness of the whole picture. You get 10 seconds to confirm, otherwise it goes back.", _risky)
	var caps: Array = Array(DisplayApplier.FPS_CAPS)
	_list_of("FPS limit", &"fps_cap", caps.map(func(c: int) -> String: return "No limit" if c == 0 else "%d FPS" % c), caps, "Most frames per second. No limit reacts fastest but runs the graphics card hot.")
	_toggle("VSync", &"vsync", "Follows the monitor. Removes tearing, adds a little input delay.")
	_section("MORE FRAMES")
	_slider("Render scale", &"render_scale", 0.05, "pct", "Sharpness of the 3D picture. Lower is faster, menus stay sharp. Works best together with an upscaler.")
	_segments("Shadows", &"gfx_shadows", ["Off", "Low", "Medium", "High"], "Resolution and softness of shadows.")
	_more_settings()
	_section("SCREEN")
	var screens := 1 if DisplayApplier.headless() else DisplayServer.get_screen_count()
	_list_of("Monitor", &"monitor", range(screens).map(func(i: int) -> String: return "Monitor %d" % (i + 1)), range(screens), "Which screen the game uses. You get 10 seconds to confirm, otherwise it goes back.", _risky)
	_refresh_label = UiStyle.label("", true, _px(22))
	_refresh_label.set_meta(&"value", true)
	_refresh_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_refresh_label.name = "MonitorRefresh"
	_refresh_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_row("Refresh rate", _refresh_label, "Reported by the screen the game is on. The FPS limit is separate.")
	_update_refresh()
	_renderer_row()
	_slider("Gamma", &"gfx_gamma", 0.01, "%.2f", "Turn until the first grey patch is just visible against black.", "grey").value_changed.connect(_paint_strip)
	_toggle("Post-processing", &"post_processing", "Colour grading, brightness, vignette and screen effects. Off shows a plain picture.")
	_slider("Weapon field of view", &"viewmodel_fov", 1.0, "%.0f°", "Weapon and hands only. Higher pushes the weapon away from the camera.")
	_section("SHARPNESS")
	var up := _segments("Upscaler", &"gfx_upscaler", ["Off", "FSR 1", "FSR 2"], "Compatibility mode uses bilinear scaling." if DisplayApplier.compatibility() else "Makes a lower render scale look sharp again, on every card. FSR 2 also smooths edges.")
	var aa := _segments("Smooth edges", &"gfx_aa", ["Off", "FXAA", "TAA", "FSR 2", "SMAA"], "FXAA is cheapest. SMAA is sharper. TAA is smoothest and slightly soft. FSR 2 smooths at full resolution.")
	if DisplayApplier.mobile():
		aa.shut = {2: true, 3: true}
		up.shut = {2: true}
	if DisplayApplier.compatibility():
		for control: Choice in [aa, up]:
			control.show_choice(0)
			control.disabled = true
	_slider("View distance", &"gfx_view_distance", 20.0, "%.0f m", "How far the world is drawn, also through scopes. Low values can hide distant targets.")
	_segments("MSAA", &"gfx_msaa", ["Off", "2x", "4x", "8x"], "Smooths the edges of shapes. Expensive at high levels.")
	_slider("Sharpening", &"gfx_sharpen", 0.05, "pct", "Useful with TAA or a lowered render scale.")
	_segments("Textures", &"gfx_texture_quality", ["Low", "Medium", "High"], "Sharpness of textures at a distance.")
	_segments("Texture filter", &"gfx_anisotropy", ["Off", "2x", "4x", "8x", "16x"], "Anisotropic filtering: keeps floors and walls sharp at flat angles. Nearly free.")
	_slider("Simpler shapes far away", &"gfx_lod_bias", 0.05, "%.2f", "Level of detail. Lower keeps full detail further away, higher is faster.")
	_section("LIGHT AND SHADOW")
	_toggle("Figure shadows", &"gfx_figure_shadows", "With shadows off, people and infected still cast one simple shadow. Very cheap.")
	_slider("Shadow distance", &"gfx_shadow_distance", 10.0, "%.0f m", "How far away shadows are drawn.")
	_toggle("Contact shadows", &"gfx_contact_shadows", "Finer shadows where objects touch the ground.")
	# The flat ambient shade replaces it, see PostFx. No dead switch.
	if not (load("res://game/fx/data/profile_hall.tres") as FxProfile).flat_shade:
		_toggle("Global light (SDFGI)", &"gfx_sdfgi", "Bounce light in real time. Very expensive.")
	_toggle("Indirect light (SSIL)", &"gfx_ssil", "Light that bounces between surfaces on screen. Costs many frames for little change, so no preset uses it.")
	_toggle("Corner shade (SSAO)", &"gfx_ssao", "Soft shade in corners and creases.")
	_segments("Corner shade quality", &"gfx_ssao_quality", ["Very low", "Low", "Medium", "High"], "Number of samples of the corner shade.")
	_toggle("Reflections (SSR)", &"gfx_ssr", "Reflections on shiny floors and metal. Costs many frames for little change, so no preset uses it.")
	_segments("Reflection quality", &"gfx_ssr_quality", ["Very low", "Low", "Medium", "High"], "Steps of the reflections.")
	_toggle("Reflection probes", &"gfx_reflections", "Local reflections in the halls.")
	_toggle("Fog", &"gfx_volfog", "Volumetric haze in the halls.")
	_segments("Fog quality", &"gfx_fog_quality", ["Low", "Medium", "High"], "Resolution of the fog. High costs more and looks almost the same.")
	_toggle("Light shafts", &"gfx_light_shafts", "Visible beams from lamps and windows.")
	_section("EFFECTS")
	_slider("Particles", &"gfx_particles", 0.05, "pct", "Amount of sparks, dust and smoke.")
	_slider("Marks on walls", &"gfx_decals", 8.0, "%.0f", "How many bullet holes and scorch marks stay visible.")
	_toggle("Bloom", &"gfx_bloom", "Glow around bright lights.")
	_toggle("Motion blur", &"gfx_motion_blur", "Blur while turning fast.")
	_slider("Motion blur strength", &"gfx_motion_blur_strength", 0.05, "pct", "How strong the motion blur is.")
	_toggle("Blurred distance", &"gfx_dof", "Depth of field: everything beyond 45 metres gets softer. Costs many frames, so no preset uses it.")
	_slider("Colour fringing", &"gfx_chromatic", 0.05, "pct", "Chromatic aberration at the edges of the screen.")
	_slider("Dark corners", &"gfx_vignette", 0.05, "pct", "Vignette.")
	_slider("Film grain", &"gfx_grain", 0.005, "%.3f", "Fine noise over the picture. 0 removes it.")
	_toggle("Screen effects", &"gfx_screen_fx", "Hit pulse, low-health vignette and impact distortion. Off keeps the picture clean.")
	_section("MOTION IN DETAIL")
	_slider("Screen shake", &"shake_scale", 0.01, "pct", "Shake from explosions, landings and impacts.")
	_slider("Head bob", &"bob_scale", 0.01, "pct", "Camera and weapon sway while walking and running.")
	_slider("Camera tilt", &"tilt_scale", 0.01, "pct", "Roll of the camera while sliding, wall-running and strafing.")
	_toggle("Wider view at speed", &"speed_fov", "Lets the field of view widen with speed at all.")
	_slider("Wider view strength", &"fov_kick_scale", 0.01, "pct", "How much the field of view widens while sprinting and at high speed.")

## Which renderer the next start uses. A wrong automatic choice is undone here, in both directions.
func _renderer_row() -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", _px(8))
	var pick := Choice.new(["Automatic", "Full", "Light"], _px(22))
	pick.name = "Renderer"
	pick.size_flags_horizontal = SIZE_EXPAND_FILL
	var again := Button.new()
	again.name = "RestartRenderer"
	again.text = "Restart now"
	var read := func() -> void:
		pick.show_choice(int(GameSettings.get_value(&"gfx_renderer")))
		again.visible = DisplayApplier.store_renderer(pick.selected)
	read.call()
	again.pressed.connect(func() -> void:
		GameSettings.save_settings()
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_node("/root/AudioDirector").quit_game())
	pick.picked.connect(func(i: int) -> void:
		GameSettings.set_value(&"gfx_renderer", i)
		read.call())
	box.add_child(pick)
	box.add_child(again)
	var row := _row("Renderer", box, "Light: fewer lighting effects, for laptops without a graphics card. Counts after a restart. Automatic picks %s here. Now running: %s." % ["Light" if DisplayApplier.weak_gpu() else "Full", "Light" if DisplayApplier.mobile() else "Full"])
	_keep(&"gfx_renderer", row, pick, read)

func _update_refresh() -> void:
	_next_refresh = Time.get_ticks_msec() + 1000
	var hz := -1.0
	if not DisplayApplier.headless():
		var monitor := DisplayServer.window_get_current_screen()
		if monitor >= 0 and monitor < DisplayServer.get_screen_count():
			hz = DisplayServer.screen_get_refresh_rate(monitor)
	_refresh_label.text = "%.0f Hz" % hz if is_finite(hz) and hz > 0 else "Unavailable"

## Fixed black and white references surround the calibrated steps.
func _grey_strip() -> Control:
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", _px(2))
	for i in GREY_STEPS.size():
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(_px(20), _px(50))
		r.size_flags_horizontal = SIZE_EXPAND_FILL
		strip.add_child(r)
	return strip

func _paint_strip(_value := 0.0) -> void:
	var b := float(GameSettings.get_value(&"gfx_brightness"))
	var g := float(GameSettings.get_value(&"gfx_gamma"))
	var strip: Control = _extra.grey
	for i in strip.get_child_count():
		var x: float = GREY_STEPS[i]
		if i > 0 and i < GREY_STEPS.size() - 1:
			x = pow(clampf(x * (1.0 + b), 0.0, 1.0), 1.0 / g)
		(strip.get_child(i) as ColorRect).color = Color(x, x, x)

# ---------------------------------------------------------------- Sound

func _build_sound() -> void:
	_slider("Master volume", &"vol_master", 0.01, "pct", "Volume of everything together.")
	_slider("Weapons", &"vol_weapons", 0.01, "pct", "Gunshots, reloads and weapon handling.")
	_slider("Enemies", &"vol_enemies", 0.01, "pct", "Voices, footsteps and weapons of enemies.")
	_slider("Effects", &"vol_sfx", 0.01, "pct", "Explosions, impacts and movement.")
	_slider("Environment", &"vol_ambience", 0.01, "pct", "Room tone, distant machinery, drips and wind.")
	_slider("Menu sounds", &"vol_ui", 0.01, "pct", "Menu clicks and skillshot chimes.")
	if AudioDirector.music.enabled:
		_slider("Music", &"vol_music", 0.01, "pct", "Music volume.")
	_toggle("Night mode", &"night_mode", "Explosions get quieter, quiet sounds louder. Good for late sessions.")
	_toggle("Sound in the background", &"background_audio", "Keeps the sound on when another window is in front.")
	_more_settings()
	_toggle("Mono", &"mono_audio", "Same sound on both ears. You no longer hear where something comes from.")

# ---------------------------------------------------------------- Controls

func _build_controls() -> void:
	_section("MOUSE")
	_slider("Mouse speed", &"sensitivity", 0.01, "%.2f", "How far the view turns per mouse movement.")
	_slider("Mouse speed while aiming", &"ads_sensitivity", 0.01, "pct", "Share of the mouse speed while aiming down sights.")
	_toggle("Invert up and down", &"invert_y", "Reverses looking up and down for mouse and controller.")
	_section("WHAT A KEY DOES")
	var modes := ["Hold", "Toggle"]
	_segments("Sprint", &"sprint_toggle", modes, "Hold: sprint while the key is down. Toggle: press once to start, again to stop.")
	_segments("Aim", &"ads_toggle", modes, "Hold: aim while the key is down. Toggle: press once to aim, again to lower the weapon.")
	_segments("Crouch", &"crouch_toggle", modes, "Hold: crouch while the key is down. Toggle: press once to crouch, again to stand.")
	_segments("Hook hold", &"hook_hold_toggle", modes, "Keep the hook key down on an enemy to lift and steer him. Hold: let go to throw. Toggle: he stays up, press again to throw. A tap always pulls.")
	_toggle("Always sprint", &"auto_sprint", "Sprints by itself while you move forward. Crouching, aiming or stopping interrupts it.")
	_section("CONTROLLER")
	_slider("Look speed", &"pad_sensitivity", 0.05, "pct", "Turn speed of the right stick.").name = "PadSpeed"
	_slider("Look speed while aiming", &"pad_ads_sensitivity", 0.01, "pct", "Share of the look speed while aiming down sights.").name = "PadADS"
	_toggle("Aim help", &"aim_assist_pad", "Helps to follow nearby targets with the stick.")
	_slider("Vibration", &"pad_vibration", 0.05, "pct", "Shots, hits, kills and landings shake the controller. 0 % turns it off.")
	_more_settings()
	_section("MOUSE")
	_slider("Mouse speed in scopes", &"scope_sensitivity", 0.05, "pct", "Only through magnified scopes, on top of the speed while aiming.").name = "MouseScope"
	_toggle("Unbuffered mouse", &"unbuffered_mouse", "Handles every single mouse report instead of one per frame. Can use more CPU with fast mice.")
	_toggle("Aim help for the mouse", &"aim_assist", "A gentle pull toward targets near the crosshair.")
	_slider("Aim help strength", &"aim_assist_strength", 0.01, "pct", "How strongly the aim help pulls.")
	_section("CONTROLLER")
	_segments("Stick response", &"pad_curve_mode", ["Standard", "Linear"], "Standard: fine control near the centre, faster turns at the edge. Linear: follows the stick directly.").name = "PadResponse"
	_slider("Look speed in scopes", &"pad_scope_sensitivity", 0.05, "pct", "Only through magnified scopes, on top of the speed while aiming.").name = "PadScope"
	_slider("Dead zone, right stick", &"pad_deadzone", 0.01, "pct", "Raise it only until the view stops drifting.").name = "PadDeadzone"
	_slider("Dead zone, left stick", &"pad_move_deadzone", 0.01, "pct", "Raise it if you walk while the stick is centred.").name = "PadMoveDeadzone"

# ---------------------------------------------------------------- Keys

func _build_keys() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", _px(8))
	var top := _new_row()
	top.custom_minimum_size.y = _px(34)
	top.add_child(head)
	_list.add_child(top)
	for column: Array in [["ACTION", 1.5], ["KEY", 1.0], ["SECOND KEY", 1.0], ["CONTROLLER", 1.0], ["", 0.62]]:
		var l := UiStyle.heading(column[0], _px(17), UiStyle.TEXT_DIM)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.size_flags_stretch_ratio = column[1]
		l.clip_text = true
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if column[0] == "ACTION" else HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(l)
	for a in Keybinds.actions():
		var title: String = BIND_NAMES.get(a, String(a).capitalize())
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", _px(8))
		var row := _new_row()
		row.add_child(line)
		var l := UiStyle.label(title, true, _px(21))
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.size_flags_stretch_ratio = 1.5
		l.clip_text = true
		line.add_child(l)
		var help: String = BIND_HELP.get(a, GROUP_HELP.Keys)
		for slot in Keybinds.MAX_SLOTS + 1:
			var b := Button.new()
			b.clip_text = true
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.add_theme_font_override("font", UiStyle.hud_font())
			b.accessibility_name = "%s, %s" % [title, ["key", "second key", "controller"][slot]]
			var id := "%s:%d" % [a, slot]
			b.pressed.connect(_start_listening.bind(id))
			_bind_buttons[id] = b
			line.add_child(b)
		var r := Button.new()
		r.text = "Reset"
		r.clip_text = true
		r.size_flags_horizontal = SIZE_EXPAND_FILL
		r.size_flags_stretch_ratio = 0.62
		r.add_theme_font_override("font", UiStyle.hud_font())
		r.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
		r.pressed.connect(func() -> void:
			Keybinds.reset_action(a)
			_refresh_binds()
			GameSettings.save_settings())
		line.add_child(r)
		row.mouse_entered.connect(_mark.bind(row, help, ""))
		for c: Control in line.get_children():
			c.mouse_entered.connect(_mark.bind(row, help, ""))
			if c is Button:
				c.focus_entered.connect(_mark.bind(row, help, ""))
		_list.add_child(row)
	_refresh_binds()

func _refresh_binds() -> void:
	for id in _bind_buttons:
		var parts: PackedStringArray = id.split(":")
		var codes := Keybinds.get_bindings(StringName(parts[0]))
		var slot := int(parts[1])
		if slot >= Keybinds.MAX_SLOTS:
			var pad := Keybinds.get_pad_binding(StringName(parts[0]))
			_bind_buttons[id].text = Keybinds.label(pad).trim_prefix("Pad ").replace("Left Stick ", "LS ").replace("Right Stick ", "RS ") if pad != "" else "-"
			continue
		_bind_buttons[id].text = Keybinds.label(codes[slot]) if slot < codes.size() else "-"

func _start_listening(id: String) -> void:
	_pending_pad = ""
	_waiting_for_release = false
	_listening = id
	_bind_buttons[id].text = "Press button" if int(id.split(":")[1]) >= Keybinds.MAX_SLOTS else "Press a key"
	_status.text = ""

func _stop_listening() -> void:
	_listening = ""
	_pending_pad = ""
	_waiting_for_release = false
	_refresh_binds()

## A held trigger can emit many motion events. Require a release and a
## second deliberate press before swapping two controller assignments.
func _capture_pad(event: InputEvent) -> String:
	var code := Keybinds.encode(event)
	if event is InputEventJoypadMotion:
		if absf(event.axis_value) < 0.25 and _pending_pad.begins_with("axis:%d:" % event.axis):
			_waiting_for_release = false
		if absf(event.axis_value) <= 0.6:
			return ""
	elif event is InputEventJoypadButton and not event.pressed:
		if code == _pending_pad:
			_waiting_for_release = false
		return ""
	if not Keybinds.is_bindable(code):
		_status.text = "Reserved control. Choose another input."
		return ""
	if _pending_pad == code:
		return "" if _waiting_for_release else code
	var action := StringName(_listening.get_slice(":", 0))
	var other := Keybinds.find_conflict(action, code)
	if other == &"" or Keybinds.get_pad_binding(action).is_empty():
		return code
	_pending_pad = code
	_waiting_for_release = true
	_status.text = "Repeat %s to swap with %s. Start cancels." % [Keybinds.label(code), String(other).capitalize()]
	return ""

func _input(event: InputEvent) -> void:
	if _listening == "" or not visible:
		return
	var code := ""
	var on_pad_slot := int(_listening.split(":")[1]) >= Keybinds.MAX_SLOTS
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_status.text = "Binding unchanged."
		_stop_listening()
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if not on_pad_slot:
			return
		get_viewport().set_input_as_handled()
		code = _capture_pad(event)
	elif on_pad_slot and not (event is InputEventKey and event.pressed and event.physical_keycode in [KEY_ESCAPE, KEY_DELETE]):
		return
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_stop_listening()
			return
		if event.physical_keycode == KEY_DELETE:
			get_viewport().set_input_as_handled()
			var p := _listening.split(":")
			var ok := Keybinds.unbind(StringName(p[0]), int(p[1]))
			if ok:
				GameSettings.save_settings()
			_status.text = "Binding cleared." if ok else "Keep at least one keyboard or mouse binding."
			if on_pad_slot:
				_status.text = "Keep the controller binding."
			_stop_listening()
			return
		code = Keybinds.encode(event)
	elif event is InputEventMouseButton and event.pressed:
		code = Keybinds.encode(event)
	if code == "":
		return
	get_viewport().set_input_as_handled()
	var parts := _listening.split(":")
	var action := StringName(parts[0])
	var res := Keybinds.bind(action, int(parts[1]), code, Keybinds.Mode.SWAP)
	if res["ok"]:
		if res["swapped"]:
			_status.text = "%s was used by %s: they swapped." % [Keybinds.label(code), String(res["conflict"]).capitalize()]
		else:
			_status.text = ""
		GameSettings.save_settings()
	else:
		_status.text = "Binding unchanged. " + String(res["reason"]).capitalize()
	_stop_listening()

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not _content.visible or not event is InputEventJoypadButton or not event.pressed:
		return
	var step := int(event.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(event.button_index == JOY_BUTTON_LEFT_SHOULDER)
	if step != 0:
		get_viewport().set_input_as_handled()
		_tabs[GROUPS[posmod(GROUPS.find(group) + step, GROUPS.size())]].grab_focus()

# ---------------------------------------------------------------- open, save, undo

func open() -> void:
	_visit = GameSettings.options_snapshot()
	_next_refresh = 0
	visible = true
	_built = Vector2.ZERO
	_fit()
	focus_group()
	UiStyle.arrive(self)

func focus_group() -> void:
	_tabs[group].grab_focus()

## Back to the defaults for everything this group shows, the advanced rows included.
func reset_group() -> void:
	_flush()
	if group == "Keys":
		Keybinds.reset_all()
		_refresh_binds()
	else:
		var before := {}
		var defaults := {}
		for key in _keys_of_group():
			before[key] = GameSettings._values[key]
			defaults[key] = GameSettings.DEFAULTS[key]
		if group == "Picture":
			for key in GameSettings.CATEGORIES.graphics:
				before[key] = GameSettings._values[key]
				defaults.erase(key)
			GameSettings.reset_category(&"graphics", false)       # knows what a PC without a graphics card needs
		GameSettings.restore_option_values(defaults)
		for key in GameSettings.RISKY_KEYS:
			if before.has(key) and before[key] != GameSettings._values[key]:
				_pending_old = before
				_confirm_display()
				return
	GameSettings.save_settings()
	_status.text = "%s reset to defaults." % group

func _keys_of_group() -> Array:
	var keys: Array = rows.keys().filter(func(key: StringName) -> bool: return GameSettings.DEFAULTS.has(key))
	if rows.has(&"difficulty"):
		keys.append_array(GameSettings.CATEGORIES.difficulty.filter(func(key: StringName) -> bool: return not key in keys))
	return keys

func _flush() -> void:
	if _save_in >= 0.0:
		_save_in = -1.0
		GameSettings.save_settings()

func _revert_visit() -> void:
	if _visit.is_empty() or _confirm.visible or _save_warning.visible or not _listening.is_empty():
		return
	_save_in = -1.0
	if GameSettings.options_snapshot() == _visit:
		_status.text = "Nothing changed since you opened the options."
		return
	_pending_old = GameSettings.preview_options_display(_visit)
	if not _pending_old.is_empty():
		_undo_pending = true
		_confirm_display()
		return
	_restore_visit()

func _restore_visit() -> void:
	_undo_pending = false
	GameSettings.restore_options(_visit)
	show_group(group)
	_close_after_save = false
	_retry_save()
	if not _save_warning.visible:
		_status.text = "Everything is as it was before."

func _dialog(title: String, tint := UiStyle.ACCENT) -> Array:
	var cover := Control.new()
	cover.theme = _content.theme
	cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cover.visible = false
	add_child(cover)
	var dim := ColorRect.new()
	dim.color = Color(UiStyle.INK, 0.94)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cover.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cover.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = _px(560)
	box.add_theme_constant_override("separation", _px(18))
	panel.add_child(box)
	box.add_child(UiStyle.masthead(title, _px(32), tint))
	var text := UiStyle.label("", false, _px(22))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", _px(14))
	box.add_child(actions)
	return [cover, text, actions]

func _dialog_button(parent: Control, id: String, text: String, press: Callable, main := false) -> Button:
	var b := Button.new()
	b.name = id
	b.text = text
	b.custom_minimum_size.y = _px(50)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", UiStyle.head_font())
	b.add_theme_font_size_override("font_size", _px(26))
	if main:
		b.add_theme_color_override("font_color", UiStyle.ACCENT)
	b.pressed.connect(press)
	parent.add_child(b)
	return b

func _build_save_warning() -> void:
	var made := _dialog("SETTINGS NOT SAVED", UiStyle.DANGER)
	_save_warning = made[0]
	_save_warning.name = "SaveWarning"
	made[1].text = "Your changes count until you quit. Check free space and write access to your profile, then try again."
	_retry = _dialog_button(made[2], "Retry", "RETRY", _retry_save, true)
	_dialog_button(made[2], "Skip", "CLOSE WITHOUT SAVING", _close_options)

func _retry_save() -> void:
	_save_in = -1.0
	if GameSettings.save_settings() != OK:
		_content.hide()
		_save_warning.show()
		_retry.text = "RETRY SAVE" if _retry.has_focus() else "RETRY"
		_retry.grab_focus()
		return
	_save_warning.hide()
	_content.show()
	if _close_after_save:
		_close_options()
	else:
		_status.text = "Settings saved."
		focus_group()

func _close_options() -> void:
	_visit.clear()
	_save_warning.hide()
	_content.show()
	visible = false
	closed.emit()

func request_close() -> void:
	if _reading != null:
		_stop_reading()
		return
	if _save_warning.visible:
		_save_warning.hide()
		_content.show()
		_status.text = "Changes count until you quit."
		focus_group()
		return
	if _confirm.visible:
		_revert_display()
		return
	if _listening != "":
		_stop_listening()
		return
	_close_after_save = true
	_retry_save()

## The bar follows the marked row, also while the page scrolls.
func _slide(delta: float) -> void:
	var on := is_instance_valid(_marked) and _marked.is_visible_in_tree()
	if on:
		var goal := _marked.global_position + Vector2(0, (_marked.size.y - _cursor.size.y) * 0.5)
		on = goal.y > _scroll.global_position.y - _cursor.size.y * 0.5 and goal.y < _scroll.global_position.y + _scroll.size.y - _cursor.size.y * 0.5
		_cursor.global_position = goal if not _cursor.visible else Vector2(goal.x, lerpf(_cursor.global_position.y, goal.y, 1.0 - exp(-32.0 * delta)))
	_cursor.visible = on

func _show_privacy() -> void:
	var made := _dialog("NETWORK AND PRIVACY")
	made[1].text = PRIVACY
	_reading = made[0]
	_dialog_button(made[2], "Close", "BACK", _stop_reading).grab_focus.call_deferred()
	_content.hide()
	_reading.show()

func _stop_reading() -> void:
	_reading.queue_free()
	_reading = null
	_content.show()
	focus_group()

## Shows the credits as an overlay inside the options (created on first use).
func open_credits() -> void:
	if _credits == null:
		_credits = (load("res://game/ui/credits_screen.tscn") as PackedScene).instantiate() as Control
		_credits.visible = false
		_credits.connect("closed", func() -> void:
			_content.show()
			focus_group())
		add_child(_credits)
	_content.hide()
	_credits.call("open")

# ---------------------------------------------------------------- display changes

## Applies a risky display change unsaved and starts the confirm countdown.
func _risky(key: StringName, value: Variant) -> void:
	_flush()
	if not _pending_old.has(key):
		_pending_old[key] = GameSettings._values[key]
	GameSettings.set_value(key, value, false)
	_confirm_display()

func _confirm_display() -> void:
	_confirm_left = REVERT_SECONDS
	_show_confirm()

func _show_confirm() -> void:
	_content.hide()
	_confirm.visible = true
	tick(0.0)
	var keep := _confirm.find_child("Keep", true, false) as Button
	var revert := _confirm.find_child("Revert", true, false) as Button
	keep.text = "UNDO ALL CHANGES" if _undo_pending else "KEEP"
	revert.text = "CANCEL UNDO" if _undo_pending else "GO BACK"
	keep.grab_focus()

func _build_confirm() -> void:
	var made := _dialog("DISPLAY")
	_confirm = made[0]
	_confirm_label = made[1]
	_dialog_button(made[2], "Keep", "Keep", _keep_display, true)
	_dialog_button(made[2], "Revert", "Go back", _revert_display)

func _process(delta: float) -> void:
	if not visible or _content == null:
		return
	tick(delta)
	if _save_in >= 0.0 and not _confirm.visible:
		_save_in -= delta
		if _save_in < 0.0:
			GameSettings.save_settings()
	_slide(delta)
	if _refresh_label != null and _refresh_label.is_visible_in_tree() and Time.get_ticks_msec() >= _next_refresh:
		_update_refresh()

## Advances the confirm countdown (also driven by tests).
func tick(delta: float) -> void:
	if _confirm == null or not _confirm.visible:
		return
	_confirm_left -= delta
	var question := "Keep this display setting?"
	if _undo_pending:
		question = "Keep this display and undo all changes made since you opened the options?"
	_confirm_label.text = "%s\nIt goes back in %d s." % [question, ceili(maxf(_confirm_left, 0.0))]
	if _confirm_left <= 0.0:
		_revert_display()

func _keep_display() -> void:
	_pending_old.clear()
	_confirm.visible = false
	_content.show()
	if _undo_pending:
		_restore_visit()
		return
	show_group(group)
	_close_after_save = false
	_retry_save()
	if not _save_warning.visible:
		_status.text = "Display settings kept for this session." if GameSettings.laptop_session() else "Display settings saved."

func _revert_display() -> void:
	var canceled_undo := _undo_pending
	_undo_pending = false
	GameSettings.restore_option_values(_pending_old)
	_keep_display()
	if not _save_warning.visible:
		_status.text = "Undo cancelled. Your changes are still active." if canceled_undo else "Display settings are back to before."
