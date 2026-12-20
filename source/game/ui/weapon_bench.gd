extends Control
## Full-screen workbench. The selection is a local preview until Equip, Replace or Remove succeeds.
signal closed

const Mods := preload("res://game/weapons/attachment_catalog.gd")
const Progress := preload("res://game/progress/attachment_progress.gd")
const Preview := preload("res://game/ui/bench_preview.gd")
const U := preload("res://game/ui/ui_style.gd")
const SLOT_NAMES := {"muzzle": "MUZZLE", "fore": "FOREND", "grip": "GRIP"}
const STATS := [
	["RECOIL", "recoil_pitch", 8.0, false, "%.2f°"],
	["RECOVERY", "recoil_recovery", 21.0, true, "%.1f/s"],
	["RANGE", "range_m", 420.0, true, "%.0f m"],
	["RELOAD", "reload_time", 4.0, false, "%.2f s"],
]

var initial_weapon: StringName = &"revolver"
var weapon_id: StringName
var slot_id: StringName = &"muzzle"
var attachment_id: StringName
var fitted: Array[String] = []
var preview_ids: Array[String] = []
var preview := Preview.new()

var _weapons := Loadout.available()
var _defs := {}
var _options: Array[String] = []
var _progress := {}
var _parts := {}
var _base: WeaponDef
var _before: WeaponDef
var _after: WeaponDef
var _comparing := false
var _full := false
var _error := false
var _closed := false
var _pad := false
var _overlay := Control.new()
var _stage := TextureRect.new()
var _tabs: Array[Button] = []
var _pins: Array[Button] = []
var _cards: Array[Button] = []
var _back: Button
var _act: Button
var _compare: Button
var _scale_ui := 1.0
var _w := 1280.0
var _h := 720.0
var _margin := 36.0
var _dock := 493.0
var _left := 0.0
var _right := 0.0
var _part_width := 0.0

func _init() -> void:
	name = "WeaponBench"
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

var _sight: Button

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = U.INK
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow := GradientTexture2D.new()
	glow.width = 384
	glow.height = 192
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.44, 0.79, 1.0])
	glow.gradient.colors = PackedColorArray([U.EDGE, U.PREVIEW, U.PANEL, U.INK])
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.52, 0.45)
	glow.fill_to = Vector2(1.19, 0.45)
	_stage.texture = glow
	_stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.draw.connect(_ground)
	add_child(preview)
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_paint)
	preview.hotspots_changed.connect(_overlay.queue_redraw)
	_sight = _button("Optic", "Cycle sight", cycle_sight, "optic")
	_back = _button("Back", "Back to loadout", request_back, "back")
	for id: StringName in _weapons:
		var def := load(Loadout.def_path(id)) as WeaponDef
		_defs[id] = def
		_tabs.append(_button("Weapon_" + String(id), def.display_name, pick_weapon.bind(id), "tab", _tabs.size()))
	for slot: String in Mods.SLOTS:
		_pins.append(_button("Slot_" + slot, SLOT_NAMES[slot], pick_slot.bind(StringName(slot)), "slot", _pins.size()))
	for i in 3:
		_cards.append(_button("Choice_%d" % i, "", _select_card.bind(i), "card", i))
	_compare = _button("Compare", "Compare with equipped parts", _toggle_compare, "compare")
	_act = _button("Action", "Equip", apply_selection, "action")
	for id: String in Mods.IDS + Mods.MASTERY.keys():
		_parts[id] = Mods.info(id)
	resized.connect(_layout)
	_layout()
	pick_weapon(initial_weapon if _weapons.has(initial_weapon) else _weapons[0])
	_pins[0].grab_focus()

func _button(key: String, title: String, callback: Callable, kind: String, index := 0) -> Button:
	var b := Button.new()
	b.name = key
	b.accessibility_name = title
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(callback)
	b.draw.connect(_paint_button.bind(b, kind, index))
	for sig in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
		sig.connect(b.queue_redraw)
	add_child(b)
	return b

func request_back() -> void:
	if _closed:
		return
	_closed = true
	hide()
	closed.emit()

func cycle_sight() -> void:
	var choices := Loadout.optics_for(weapon_id)
	var index := choices.find(Loadout.optic_of(weapon_id))
	Loadout.set_optic(weapon_id, choices[(index + 1) % choices.size()])
	_refresh()

func pick_weapon(id: StringName) -> void:
	if not _defs.has(id):
		return
	weapon_id = id
	_base = _defs[id]
	fitted = Progress.equipped(id)
	for part: String in Mods.IDS + Mods.MASTERY.keys():
		_progress[part] = Progress.status(StringName(part), weapon_id)
	pick_slot(slot_id)

func _installed(slot: String) -> String:
	for part in fitted:
		if Mods.slot_of(part) == slot:
			return part
	return ""

func pick_slot(id: StringName) -> void:
	if not Mods.SLOTS.has(String(id)):
		return
	slot_id = id
	_options.clear()
	for part: String in Mods.IDS + Mods.MASTERY.keys():
		if Mods.slot_of(part) == String(id) and Mods.compatible(weapon_id, part):
			_options.append(part)
	var choice := _installed(String(id))
	attachment_id = StringName(choice if not choice.is_empty() else _options[0])
	_comparing = false
	_refresh()

func _select_card(index: int) -> void:
	preview_attachment(StringName(_options[index]))

func preview_attachment(id: StringName) -> void:
	var part := String(id)
	if not Mods.compatible(weapon_id, part):
		return
	if Mods.slot_of(part) != String(slot_id):
		pick_slot(StringName(Mods.slot_of(part)))
	attachment_id = id
	_comparing = false
	_refresh()

func _toggle_compare() -> void:
	_comparing = not _comparing
	_refresh()

func _candidate() -> Array[String]:
	var selected: Array[String] = []
	for id in fitted:
		if Mods.slot_of(id) != String(slot_id):
			selected.append(id)
	selected.append(String(attachment_id))
	return selected

func apply_selection() -> bool:
	var id := String(attachment_id)
	var removing := fitted.has(id)
	if _full or not Progress.unlocked(attachment_id, weapon_id) or (_comparing and not removing):
		return false
	var next := _candidate()
	if removing:
		next.erase(id)
	if not Progress.equip(weapon_id, next):
		_error = true
		_overlay.queue_redraw()
		return false
	fitted = Progress.equipped(weapon_id)
	_comparing = removing
	_refresh()
	_cards[_options.find(id)].grab_focus()
	return true

func _refresh() -> void:
	_error = false
	var id := String(attachment_id)
	var installed := _installed(String(slot_id))
	var wearing := id == installed
	_full = installed.is_empty() and fitted.size() >= Mods.MAX_EQUIPPED
	var testing := not _comparing and not wearing and not _full
	preview_ids = _candidate() if testing else fitted.duplicate()
	_before = Mods.apply(_base, fitted) if testing else _base
	_after = Mods.apply(_base, preview_ids)
	_sight.disabled = Loadout.optics_for(weapon_id).size() < 2
	_sight.accessibility_name = "Sight: %s" % Loadout.OPTIC_NAMES[Loadout.optic_of(weapon_id)]
	_sight.tooltip_text = LoadoutPanel.OPTIC_INFO[Loadout.optic_of(weapon_id)]
	_sight.queue_redraw()
	preview.show_weapon(weapon_id, preview_ids)
	_compare.disabled = wearing or _full
	_compare.accessibility_name = _compare_text()
	_act.disabled = _full or _comparing or not _progress[id].unlocked
	_act.accessibility_name = _action_text()
	for i in _cards.size():
		var part := _options[i]
		var details: Dictionary = _parts[part]
		_cards[i].accessibility_name = "%s. %s, %s. %s" % [details.name, details.benefit, details.cost, _state(part)]
	for i in _pins.size():
		var slot: String = Mods.SLOTS[i]
		var active := _installed(slot)
		_pins[i].accessibility_name = "%s, %s" % [SLOT_NAMES[slot], _parts[active].name if not active.is_empty() else "Empty"]
	_focus_links()
	_overlay.queue_redraw()
	for b in _tabs + _pins + _cards + [_compare, _act, _back]:
		b.queue_redraw()

func _action_text() -> String:
	if fitted.has(String(attachment_id)):
		return "REMOVE"
	if _full:
		return "LIMIT REACHED"
	if not _progress[String(attachment_id)].unlocked:
		return "LOCKED"
	return "EQUIP" if _installed(String(slot_id)).is_empty() else "REPLACE"

func _compare_text() -> String:
	if _full or fitted.has(String(attachment_id)):
		return "EQUIPPED VIEW"
	return "SHOW PREVIEW" if _comparing else "SHOW EQUIPPED"

func _state(id: String) -> String:
	if fitted.has(id):
		return "EQUIPPED"
	return "READY" if _progress[id].unlocked else "LOCKED"

func _link(b: Button, left: Button, right: Button, up: Button, down: Button) -> void:
	b.focus_neighbor_left = b.get_path_to(left)
	b.focus_neighbor_right = b.get_path_to(right)
	b.focus_neighbor_top = b.get_path_to(up)
	b.focus_neighbor_bottom = b.get_path_to(down)

func _focus_links() -> void:
	var slot := _pins[Mods.SLOTS.find(String(slot_id))]
	var tab := _tabs[_weapons.find(weapon_id)]
	var card := _cards[_options.find(String(attachment_id))]
	var side := _act if not _act.disabled else (_compare if not _compare.disabled else card)
	_link(_back, _tabs[-1], _tabs[0], card, _pins[0])
	for i in _tabs.size():
		_link(_tabs[i], _tabs[i - 1] if i > 0 else _back, _tabs[i + 1] if i + 1 < _tabs.size() else _back, card, slot)
	for i in _pins.size():
		_link(_pins[i], _pins[posmod(i - 1, 3)], _pins[(i + 1) % 3], tab, card)
	_link(_cards[0], slot, side, slot, _cards[1])
	_link(_cards[1], slot, side, _cards[0], _cards[2])
	_link(_cards[2], slot, side, _cards[1], side if side != card else slot)
	_link(_compare, card, _act if not _act.disabled else card, slot, card)
	_link(_act, _compare if not _compare.disabled else card, card, slot, card)
	var order: Array = [_back] + _tabs + _pins + _cards
	if not _sight.disabled:
		_link(_sight, _back, tab, _back, _pins[0])
		_back.focus_neighbor_bottom = _back.get_path_to(_sight)
		_pins[0].focus_neighbor_top = _pins[0].get_path_to(_sight)
		order.insert(1, _sight)
	for b in [_compare, _act]:
		b.focus_mode = FOCUS_NONE if b.disabled else FOCUS_ALL
		if not b.disabled:
			order.append(b)
	for i in order.size():
		var b: Button = order[i]
		b.focus_next = b.get_path_to(order[(i + 1) % order.size()])
		b.focus_previous = b.get_path_to(order[i - 1])

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _closed or not _base:
		return
	if event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton:
		var pad := event is InputEventJoypadButton
		if pad != _pad:
			_pad = pad
			_overlay.queue_redraw()
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			var step := 1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1
			var index := posmod(_weapons.find(weapon_id) + step, _tabs.size())
			pick_weapon(_weapons[index])
			_tabs[index].grab_focus()
			get_viewport().set_input_as_handled()

# All coordinates are converted to real pixels so fonts and the 3D viewport remain sharp at 1440p.
func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = (Vector2(x, y) * _scale_ui).round()
	c.size = (Vector2(w, h) * _scale_ui).round()
	c.queue_redraw()

func _layout() -> void:
	if not _act or size.x < 1 or size.y < 1:
		return
	_scale_ui = maxf(0.01, minf(size.x / 1280.0, size.y / 720.0))
	_w = size.x / _scale_ui
	_h = size.y / _scale_ui
	_margin = maxf(36, (_w - 1536) * 0.5)
	var width := _w - _margin * 2
	_dock = _h - 227
	_left = _margin + width * 0.322
	_right = _margin + width * 0.655
	_part_width = _right - _left - 46
	_place(_stage, 0, 62, _w, _dock - 62)
	_place(preview, _margin + 11, 72, width - 22, _dock - 81)
	_place(_sight, _w - _margin - 168, 141, 168, 40)
	_place(_back, _margin - 9, 10, 98, 42)
	var pitch := (width - 348) / _tabs.size()
	for i in _tabs.size():
		_place(_tabs[i], _margin + 348 + pitch * i, 7, pitch - 5, 48)
	_place(_pins[0], _margin, _dock - 161, 166, 49)
	_place(_pins[1], _w * 0.405 - 83, 83, 166, 49)
	_place(_pins[2], _w - _margin - 166, _dock - 83, 166, 49)
	for i in _cards.size():
		_place(_cards[i], _left + 23, _dock + 40 + 47 * i, _part_width, 43)
	var actions := _w - _margin - _right - 22
	_place(_compare, _right + 22, _dock + 132, actions * 0.48 - 5, 44)
	_place(_act, _right + 27 + actions * 0.48, _dock + 132, actions * 0.52 - 5, 44)
	_overlay.queue_redraw()

func _rect(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	c.draw_rect(Rect2(Vector2(x, y) * _scale_ui, Vector2(w, h) * _scale_ui), col)

func _line(c: CanvasItem, a: Vector2, b: Vector2, col: Color, width := 1.0) -> void:
	c.draw_line(a * _scale_ui, b * _scale_ui, col, maxf(1, width * _scale_ui), true)

func _type(c: CanvasItem, value: String, x: float, y: float, pts: int, tint: Color,
		width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, bold := false) -> void:
	var font := U.head_font() if bold else U.hud_font()
	var px := maxi(1, roundi(pts * _scale_ui))
	var limit := width * _scale_ui
	if width > 0:
		var measured := U.text_width(value, px, font)
		if measured > limit:
			px = maxi(1, floori(px * limit / measured))
	var baseline := y * _scale_ui + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	c.draw_string(font, Vector2(x * _scale_ui, baseline).round(), value, align, limit, px, tint)

func _ground() -> void:
	var h := _stage.size.y / _scale_ui
	# Restrained drafting marks and a soft pool under the suspended weapon.
	for i in 32:
		var q := 1.0 - i / 32.0
		var span := Vector2((_w - 2 * _margin) * 0.39 * q, 13 * q + 2)
		_stage.draw_set_transform(Vector2(_w * 0.5, h - 43) * _scale_ui, 0, span * _scale_ui)
		_stage.draw_circle(Vector2.ZERO, 1, Color(U.INK, 0.036), true, -1.0, true)
	_stage.draw_set_transform(Vector2.ZERO)
	for i in 65:
		var x := _margin + (_w - 2 * _margin) * i / 64.0
		var tick := 10 if i % 8 == 0 else (6 if i % 4 == 0 else 3)
		_rect(_stage, x, h - 15 - tick, 1, tick, Color(U.TEXT_DIM, 0.38 if i % 8 == 0 else 0.2))

func _paint() -> void:
	if not _base:
		return
	var c := _overlay
	var right := _w - _margin
	_rect(c, 0, 61, _w, 1, U.EDGE)
	_rect(c, _margin + 104, 17, 1, 28, U.EDGE)
	for i in 3:
		var anchor := Vector2(_margin + 121 + i * 7.8, 41)
		_line(c, anchor, anchor + Vector2(8, -20), U.ACCENT, 4.7)
	_type(c, "WEAPON BENCH", _margin + 160, 30, 25, U.TEXT, 166, HORIZONTAL_ALIGNMENT_LEFT, true)
	_type(c, LoadoutPanel.model_name(weapon_id).to_upper(), _margin, 101, 43, U.TEXT, 319, HORIZONTAL_ALIGNMENT_LEFT, true)
	var ammo := "%d ROUNDS" % _base.mag_size
	if _base.burst_size > 1:
		ammo += "   /   " + LoadoutPanel.fire_mode(_base).to_upper()
		_type(c, LoadoutPanel.burst_rates(_base), _margin + 1, 158, 17, U.TEXT, 328)
	_type(c, ammo, _margin + 1, 136, 17, U.TEXT_DIM, 300)
	_type(c, "EQUIPPED", right - 169, 102, 17, U.TEXT_DIM)
	_type(c, "%d / %d" % [fitted.size(), Mods.MAX_EQUIPPED], right - 74, 99, 29, U.TEXT, 74, HORIZONTAL_ALIGNMENT_RIGHT, true)
	U.segments(c, Rect2(Vector2(right - 168, 124) * _scale_ui, Vector2(168, 5) * _scale_ui),
			Mods.MAX_EQUIPPED, float(fitted.size()) / Mods.MAX_EQUIPPED, U.ACCENT)
	for i in _pins.size():
		_leader(i)
	_rect(c, 0, _dock, _w, _h - _dock, U.INK)
	_rect(c, 0, _dock, _w, 1, U.EDGE)
	_rect(c, _left, _dock + 19, 1, 157, Color(U.EDGE, 0.7))
	_rect(c, _right, _dock + 19, 1, 157, Color(U.EDGE, 0.7))
	_stats()
	_type(c, SLOT_NAMES[String(slot_id)] + " OPTIONS", _left + 23, _dock + 23, 18, U.TEXT, 198, HORIZONTAL_ALIGNMENT_LEFT, true)
	_type(c, "SELECT TO PREVIEW", _right - 174, _dock + 24, 15, U.TEXT_DIM, 151, HORIZONTAL_ALIGNMENT_RIGHT)
	_inspector()
	_rect(c, 0, _h - 37, _w, 1, Color(U.EDGE, 0.72))
	var hint := "LB / RB   Change weapon      ·      Right stick   Rotate" if _pad else "Drag to rotate      ·      Release to center"
	_type(c, hint, _margin, _h - 18, 16, U.TEXT_DIM, 516)
	var note := "Attachments apply in Push and Arena. Daily uses stock weapons."
	_type(c, note, right - 542, _h - 18, 16, U.TEXT_DIM, 542, HORIZONTAL_ALIGNMENT_RIGHT)

func _leader(index: int) -> void:
	var id := StringName(Mods.SLOTS[index])
	var active := slot_id == id
	var point := preview.hotspot(id)
	if not point.is_finite() or not Rect2(Vector2.ZERO, preview.size).has_point(point):
		return
	point += preview.position
	var b := _pins[index]
	var origin := b.position + b.size * 0.5
	var delta := point - origin
	var normal := Vector2.DOWN if delta.y >= 0 else Vector2.UP
	if absf(delta.x) > absf(delta.y) * 2.8:
		normal = Vector2.RIGHT if delta.x >= 0 else Vector2.LEFT
	var start := origin + b.size * normal * 0.49
	var bend := start + normal * minf(30 * _scale_ui, delta.length() * 0.3)
	var path := PackedVector2Array([start, bend, point])
	var color := U.ACCENT if active else U.PREVIEW_KEY
	_overlay.draw_polyline(path, Color(U.INK, 0.78), _scale_ui * 3.7, true)
	_overlay.draw_polyline(path, Color(color, 1.0 if active else 0.73), _scale_ui * 1.45, true)
	_overlay.draw_circle(point, 6.4 * _scale_ui, U.INK, true, -1, true)
	_overlay.draw_circle(point, 5.4 * _scale_ui, color, false, 1.7 * _scale_ui, true)
	_overlay.draw_circle(point, 2.15 * _scale_ui, color, true, -1, true)

func _stats() -> void:
	var c := _overlay
	var edge := _left - 22
	var cap := "VS EQUIPPED" if preview_ids != fitted else "VS STOCK"
	_type(c, "PERFORMANCE", _margin, _dock + 23, 18, U.TEXT, 182, HORIZONTAL_ALIGNMENT_LEFT, true)
	_type(c, cap, edge - 116, _dock + 23, 15, U.TEXT_DIM, 116, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in STATS.size():
		var row: Array = STATS[i]
		var y := _dock + 58 + i * 35
		var prev := float(_before.get(row[1]))
		var current := float(_after.get(row[1]))
		var diff := current - prev
		var changed := not is_equal_approx(prev, current)
		var good := (diff > 0.0) == bool(row[3])
		var col := U.VITAL if good else U.DANGER
		var start := _margin + 83
		var width := edge - 143 - start
		var base := width * clampf(prev / float(row[2]), 0, 1)
		var now := width * clampf(current / float(row[2]), 0, 1)
		_type(c, row[0], _margin, y, 16, U.TEXT_DIM, 80)
		_rect(c, start, y - 2.5, width, 5, U.EDGE)
		_rect(c, start, y - 2.5, minf(base, now), 5, U.TEXT)
		if changed:
			_rect(c, start + minf(base, now), y - 2.5, maxf(1.7, absf(now - base)), 5, col)
			_rect(c, start + now, y - 5, 1, 10, col)
		_type(c, row[4] % current, edge - 132, y, 19, U.TEXT, 72, HORIZONTAL_ALIGNMENT_RIGHT)
		var change := "%+.0f%%" % (100.0 * diff / maxf(prev, 0.001)) if changed else "—"
		_type(c, change, edge - 56, y, 18, col if changed else U.EDGE, 56, HORIZONTAL_ALIGNMENT_RIGHT)

func _inspector() -> void:
	var c := _overlay
	var x := _right + 22
	var width := _w - _margin - x
	var id := String(attachment_id)
	var part: Dictionary = _parts[id]
	var status: Dictionary = _progress[id]
	var mode := "PREVIEW" if preview_ids != fitted else "EQUIPPED VIEW"
	if _full:
		mode = "AT CAPACITY"
	_type(c, mode, x, _dock + 23, 18, U.ACCENT, 173, HORIZONTAL_ALIGNMENT_LEFT, true)
	_type(c, _state(id), x + width - 132, _dock + 23, 16, U.VITAL if status.unlocked else U.TEXT_DIM, 132, HORIZONTAL_ALIGNMENT_RIGHT)
	_type(c, part.name, x, _dock + 52, 26, U.TEXT, width, HORIZONTAL_ALIGNMENT_LEFT, true)
	_type(c, part.benefit, x, _dock + 79, 18, U.VITAL, width * 0.48)
	_type(c, part.cost, x + width * 0.48, _dock + 79, 18, U.DANGER, width * 0.52, HORIZONTAL_ALIGNMENT_RIGHT)
	var task: String = status.task
	if _full:
		task = "Remove a part before fitting another."
	if _error:
		task = "Could not save changes."
	_type(c, task, x, _dock + 104, 16, U.DANGER if _error else U.TEXT_DIM, width - 68)
	_type(c, "%d / %d" % [status.current, status.goal], x + width - 60, _dock + 104, 16,
			U.TEXT_DIM, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	U.segments(c, Rect2(Vector2(x, _dock + 118) * _scale_ui, Vector2(width, 3) * _scale_ui),
			status.goal, float(status.current) / maxf(1, status.goal), U.VITAL if status.unlocked else U.ACCENT)

func _paint_button(b: Button, kind: String, index: int) -> void:
	if not _base:
		return
	var extent := b.size / _scale_ui
	var h := extent.y
	var w := extent.x
	var hover := b.is_hovered() and not b.disabled
	var focus := b.has_focus() and not b.disabled
	var frame := Color(U.EDGE, 0)
	match kind:
		"optic":
			_rect(b, 0, 0, w, h, U.PANEL_LIGHT if hover else U.PANEL)
			var title := String(Loadout.OPTIC_NAMES[Loadout.optic_of(weapon_id)]).to_upper()
			_type(b, title if b.disabled else title + "    >", 10, h * 0.5, 18, U.TEXT_DIM if b.disabled else U.ACCENT, w - 20, HORIZONTAL_ALIGNMENT_CENTER, true)
		"back":
			var tint := U.ACCENT if hover else U.TEXT_DIM
			_line(b, Vector2(17, 15), Vector2(11, 21), tint, 2)
			_line(b, Vector2(11, 21), Vector2(17, 27), tint, 2)
			_type(b, "BACK", 29, h * 0.5, 18, tint)
		"tab":
			var active := weapon_id == _weapons[index]
			var def: WeaponDef = _defs[_weapons[index]]
			if active or hover:
				_rect(b, 0, 0, w, h, Color(U.ACCENT, 0.11) if active else U.PANEL_LIGHT)
			if active:
				_rect(b, 0, h - 2, w, 2, U.ACCENT)
			_type(b, def.display_name.to_upper(), 7, h * 0.5, 18,
					U.ACCENT if active else (U.TEXT if hover else U.TEXT_DIM), w - 14, HORIZONTAL_ALIGNMENT_CENTER, true)
		"slot":
			var slot: String = Mods.SLOTS[index]
			var active := String(slot_id) == slot
			var installed := _installed(slot)
			var color := U.ACCENT if active else U.TEXT_DIM
			U.hud_plate(b, Rect2(Vector2.ZERO, b.size), _scale_ui, 1, color if active else Color(color, 0.4))
			var center := Vector2(26, h * 0.5)
			b.draw_circle(center * _scale_ui, 12 * _scale_ui, color, false, 1.5 * _scale_ui, true)
			if installed.is_empty():
				_line(b, center - Vector2(5, 0), center + Vector2(5, 0), color, 1.7)
				_line(b, center - Vector2(0, 5), center + Vector2(0, 5), color, 1.7)
			else:
				_line(b, center + Vector2(-5, 0), center + Vector2(-1, 4), U.VITAL, 2)
				_line(b, center + Vector2(-1, 4), center + Vector2(6, -4), U.VITAL, 2)
			var testing := active and preview_ids != fitted
			var caption: String = _parts[installed].name if not installed.is_empty() else "Empty"
			if testing:
				caption = "Preview"
			_type(b, SLOT_NAMES[slot], 48, 15.5, 18, color, w - 57, HORIZONTAL_ALIGNMENT_LEFT, true)
			_type(b, caption, 48, 34, 15, U.TEXT_DIM, w - 57)
			frame = U.ACCENT_DIM if active else Color(U.EDGE, 0.9)
		"card":
			var part := _options[index]
			var selected := part == String(attachment_id)
			var tone := U.ACCENT if selected else U.TEXT_DIM
			_rect(b, 0, 0, w, h, U.PANEL_LIGHT if selected or hover else U.PANEL)
			frame = U.ACCENT if selected else U.EDGE
			if selected:
				_rect(b, 0, 0, 3, h, U.ACCENT)
			_part_icon(b, Vector2(38, h * 0.5), part, tone)
			_rect(b, 70, 11, 1, h - 22, Color(U.EDGE, 0.67))
			_type(b, _parts[part].name, 86, h * 0.5, 21, U.TEXT, w - 184, HORIZONTAL_ALIGNMENT_LEFT, true)
			var state := _state(part)
			if state == "LOCKED":
				_lock(b, Vector2(w - 76, h * 0.5), U.TEXT_DIM)
			_type(b, state, w - 77, h * 0.5, 14, U.VITAL if state == "EQUIPPED" else U.TEXT_DIM, 62, HORIZONTAL_ALIGNMENT_RIGHT)
		"compare", "action":
			var primary := kind == "action" and not b.disabled
			var bg := U.ACCENT if primary else U.PANEL
			var fg := U.INK if primary else (U.TEXT_DIM if b.disabled else U.TEXT)
			if hover and primary:
				bg = bg.lightened(0.13)
			_rect(b, 0, 0, w, h, bg)
			frame = U.ACCENT if primary else U.EDGE
			var title := _action_text() if kind == "action" else _compare_text()
			_type(b, title, 7, h * 0.5, 19 if primary else 16, fg, w - 14, HORIZONTAL_ALIGNMENT_CENTER, true)
	if hover:
		frame = U.PREVIEW_KEY
	if frame.a > 0:
		b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(-0.5 * _scale_ui), frame, false, _scale_ui)
	if focus:
		b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(2.5 * _scale_ui), U.TEXT, false, 1.6 * _scale_ui)

func _lock(c: Control, center: Vector2, tint: Color) -> void:
	c.draw_arc((center + Vector2(0, -2)) * _scale_ui, 3.45 * _scale_ui, PI, TAU, 12, tint, 1.65 * _scale_ui, true)
	_rect(c, center.x - 5, center.y - 2, 10, 8, tint)
	_rect(c, center.x - 0.8, center.y, 1.6, 3, U.INK)

# Purpose-built monochrome part silhouettes. All controls share the existing UI palette.
func _part_icon(c: Control, origin: Vector2, part: String, tint: Color) -> void:
	var x := origin.x
	var y := origin.y
	match part:
		"brake", "extension", "compensator":
			var brake := part != "extension"
			var tube := 29.0 if brake else 40.0
			var radius := 8.5 if brake else 5.5
			_rect(c, x - tube * 0.5 - 2, y - radius, tube, radius * 2, tint)
			_rect(c, x + tube * 0.5 - 1, y - 5, 7, 10, tint)
			_rect(c, x - tube * 0.5 - 5, y - radius + 1, 2, 2 * radius - 2, tint)
			if brake:
				for i in 3:
					_rect(c, x - 12 + 8 * i, y - 5.5, 4.5, 11, U.INK)
			else:
				for i in 4:
					_rect(c, x + 7 + 2.8 * i, y - 5.5, 1.1, 11, U.INK)
		"brace", "rail", "counterweight":
			_rect(c, x - 21, y - 7, 42, 4, tint)
			if part != "rail":
				_rect(c, x - 15, y - 1, 30, 11, tint)
				_rect(c, x - 12, y + 2, 24, 2, U.INK)
			else:
				for i in 7:
					_rect(c, x - 20 + i * 6, y - 3, 4, 8, tint)
				_rect(c, x - 21, y + 5, 42, 2, tint)
		"wrap", "quickgrip", "index_grip":
			var points := PackedVector2Array()
			for p: Vector2 in [Vector2(-12, -14), Vector2(10, -14), Vector2(7, -7),
					Vector2(14, 14), Vector2(-3, 14), Vector2(-10, -6)]:
				points.append((origin + p) * _scale_ui)
			c.draw_colored_polygon(points, tint)
			for i in 4:
				var left := origin + Vector2(-7 + 2 * i, -4 + 5 * i)
				_line(c, left, left + Vector2(12, -4 if part == "wrap" else 0), U.INK, 1.6)
