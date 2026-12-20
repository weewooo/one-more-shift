class_name LoadoutPanel
extends PanelContainer
## Pre-run loadout: a weapon list on the left (picture, name, slot), one large side view of the inspected gun on the right
## with its attachment selector (previous / next) and stats. Exactly two weapons are equipped; equipping a third replaces
## the oldest pick. Persists through Loadout.save(). Esc = back. Mouse, keyboard and gamepad all work (Left/Right on a
## weapon row also cycles the optic).

signal start_pressed
signal closed

const Preview := preload("res://game/ui/loadout_preview.gd")
const Progress := preload("res://game/progress/attachment_progress.gd")
const Mods := preload("res://game/weapons/attachment_catalog.gd")
const BENCH := "res://game/ui/weapon_bench.gd"
## Fictional model names per weapon id (the def's display_name stays the weapon class).
const MODEL_NAMES := {
	&"dmr": "Sable D6", &"lmg": "Forge H60",
	&"revolver": "Marshal .44", &"pump": "Bulwark 12", &"ar": "Harrow AR-7", &"carbine": "Kestrel C3", &"smg": "Wasp S9", &"sniper": "Longwatch LR",
}
const OPTIC_INFO := {
	&"iron": "Open sights. Fast, no zoom.", &"red_dot": "Bright dot. Clear view, quick target pickup.",
	&"holo": "Green circle and dot. Wide window for moving targets.",
	&"scope": "Magnified view. Slower to raise.",
}

var cards := {}            ## StringName -> Button (weapon rows)
var optic_buttons := {}    ## StringName -> Button (kept for tests/tools; rows no longer carry one)
var picks: Array[StringName] = []
var start_button: Button
var bench_button := Button.new()
var bench: Control
var _return_focus: Control
var back_button: Button
var prev_button: Button
var next_button: Button
var _list: VBoxContainer
var _hint: Label
var _preview := Preview.new()
var _thumbs := {}          ## StringName -> SubViewport
var _thumb_rects := {}     ## StringName -> TextureRect
var _slot_chips := {}      ## StringName -> Label
var _name_big := UiStyle.heading("", 48, UiStyle.TEXT)
var _class_label := UiStyle.label("", true, 20)
var _slot_label := UiStyle.heading("", 22)
var _burst := UiStyle.label("", true, 18)
var _stat_box := HBoxContainer.new()
var _optic_name := UiStyle.heading("", 30, UiStyle.TEXT)
var _optic_info := UiStyle.label("", true, 17)
var _optic_count := UiStyle.label("", true, 17)
var _inspected: StringName
var _original_slots: Array[StringName]
var _original_optics := {}
var _original_parts := {}
var _profiles := preload("res://game/ui/loadout_profiles.gd").new()

func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BOTH
	add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 1, 3, 20))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var header := UiStyle.masthead("LOADOUT", 40)
	v.add_child(header)
	var drag := UiStyle.label("Drag to rotate     ·     Double-click to reset", true, 18)
	drag.size_flags_horizontal = SIZE_EXPAND_FILL
	drag.size_flags_vertical = SIZE_SHRINK_END
	drag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(drag)
	bench_button.name = "Workbench"
	bench_button.text = "WORKBENCH"
	bench_button.tooltip_text = "Inspect attachments and unlock challenges. Press T or controller X."
	bench_button.custom_minimum_size = Vector2(188, 46)
	bench_button.pressed.connect(open_bench)
	header.add_child(bench_button)
	v.add_child(_profiles)
	_profiles.committed.connect(_profile_changed)
	_profiles.feedback.connect(func(message: String) -> void: _hint.text = message)
	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 16)
	main.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(main)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.custom_minimum_size.x = 370
	main.add_child(_list)
	main.add_child(_build_stage())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	back_button = Button.new()
	back_button.text = "Back"
	back_button.custom_minimum_size = Vector2(160, 52)
	back_button.pressed.connect(close)
	h.add_child(back_button)
	_hint = UiStyle.label("", true, 18)
	_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Keep this short footer on one line. Wrapping before the HBox has a width inflates the panel height.
	h.add_child(_hint)
	start_button = Button.new()
	start_button.text = "START PUSH"
	start_button.custom_minimum_size = Vector2(240, 52)
	UiStyle.primary(start_button)
	start_button.pressed.connect(_on_start)
	h.add_child(start_button)

## Large right side: dark ground, name, the gun, stats and the attachment selector.
func _build_stage() -> Control:
	var stage := PanelContainer.new()
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	stage.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.INK, UiStyle.EDGE, 1, 2, 0))
	var ground := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([UiStyle.EDGE, UiStyle.PREVIEW, UiStyle.INK])
	grad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.48, 0.34)
	gt.fill_to = Vector2(1.08, 0.34)
	gt.width = 256
	gt.height = 256
	ground.texture = gt
	ground.stretch_mode = TextureRect.STRETCH_SCALE
	ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	stage.add_child(ground)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 18)
	stage.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	m.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	col.add_child(top)
	_name_big.size_flags_vertical = SIZE_SHRINK_END
	top.add_child(_name_big)
	_class_label.size_flags_vertical = SIZE_SHRINK_END
	_class_label.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_class_label)
	_slot_label.size_flags_vertical = SIZE_SHRINK_END
	top.add_child(_slot_label)
	col.add_child(_preview)
	_stat_box.add_theme_constant_override("separation", 24)
	col.add_child(_burst)
	col.add_child(_stat_box)
	col.add_child(HSeparator.new())
	_optic_count.add_theme_color_override("font_color", UiStyle.ACCENT)
	var sel := HBoxContainer.new()
	sel.add_theme_constant_override("separation", 12)
	col.add_child(sel)
	prev_button = _arrow("<", -1, "Previous optic (Left)")
	sel.add_child(prev_button)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	_optic_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_optic_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_optic_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_optic_name)
	mid.add_child(_optic_info)
	mid.add_child(_optic_count)
	sel.add_child(mid)
	next_button = _arrow(">", 1, "Next optic (Right)")
	sel.add_child(next_button)
	return stage

func _arrow(text: String, dir: int, tip: String) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(72, 60)
	b.add_theme_font_override("font", UiStyle.head_font())
	b.add_theme_font_size_override("font_size", 34)
	b.pressed.connect(func() -> void:
		if _inspected != &"":
			cycle_optic(_inspected, dir))
	return b

func _profile_changed() -> void:
	_remember()
	for id in cards:
		_bake_thumb(id)
	_inspect(picks[0])
	_fit()

func _remember() -> void:
	_original_parts = Loadout.snapshot().parts
	picks = Loadout.slots()
	_original_slots = picks.duplicate()
	for id in Loadout.available():
		_original_optics[id] = Loadout.optic_of(id)

func open() -> void:
	_profiles.refresh()
	_remember()
	refresh()
	visible = true
	if not picks.is_empty():
		_inspect(picks[0])
	_fit()
	_fit.call_deferred()
	if is_inside_tree() and not picks.is_empty():
		(cards[picks[0]] as Button).grab_focus.call_deferred()

## A sibling fills the viewport independently of the scaled loadout panel.
func open_bench() -> void:
	if not is_visible_in_tree() or is_instance_valid(bench) or _inspected == &"":
		return
	var screen := load(BENCH) as GDScript
	if screen == null or not screen.can_instantiate():
		return
	_return_focus = get_viewport().gui_get_focus_owner()
	bench = screen.new() as Control
	bench.set("initial_weapon", _inspected)
	bench.connect(&"closed", _close_bench, CONNECT_ONE_SHOT)
	bench.theme = theme
	hide()
	get_parent().add_child(bench)
	bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _close_bench() -> void:
	bench.hide()
	bench.queue_free()
	bench = null
	show()
	for id in cards:
		_bake_thumb(id)
	_inspect(_inspected)
	_fit()
	var target := _return_focus if is_instance_valid(_return_focus) and is_ancestor_of(_return_focus) else bench_button
	target.grab_focus.call_deferred()

func _fit() -> void:
	if not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	custom_minimum_size = Vector2(clampf(vs.x * 0.93, 920.0, 1920.0), clampf(vs.y * 0.92, 580.0, 1000.0))
	_list.custom_minimum_size.x = clampf(vs.x * 0.30, 380.0, 488.0)
	for thumb in _thumb_rects.values():
		thumb.custom_minimum_size.x = _list.custom_minimum_size.x - 260.0
	# Shrinking the viewport must also clear the old panel size before calculating its pivot.
	reset_size()
	pivot_offset = size * 0.5
	position = (vs - size) * 0.5
	var ratio := (vs - Vector2(16, 16)) / size.max(Vector2.ONE)
	scale = Vector2.ONE * clampf(minf(ratio.x, ratio.y), 0.01, 1.0)
	if not get_viewport().size_changed.is_connected(_fit):
		get_viewport().size_changed.connect(_fit)

func close() -> void:
	if _original_slots.size() == 2:
		if not Loadout.restore_parts(_original_parts) and _original_parts != Loadout.snapshot().parts:
			_hint.text = "Could not restore attachments."
			return
		Loadout.set_slots(_original_slots[0], _original_slots[1])
		for id in _original_optics:
			Loadout.set_optic(id, _original_optics[id])
	visible = false
	closed.emit()

## Display name of the model (fictional), e.g. "Harrow AR-7".
static func model_name(id: StringName) -> String:
	return MODEL_NAMES.get(id, String(id).capitalize())

static func fire_mode(d: WeaponDef) -> String:
	return "%d-round burst" % d.burst_size if d.burst_size > 1 else d.display_name

static func burst_rates(d: WeaponDef) -> String:
	var interval := maxf(d.fire_interval, 0.01)
	var cycle := interval * (d.burst_size - 1) + d.burst_recovery
	return "%d RPM within burst   /   %d RPM sustained" % [roundi(60.0 / interval), roundi(60.0 * d.burst_size / cycle)]

## Rebuild the rows from whatever weapon defs exist right now.
func refresh() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	cards.clear()
	_thumb_rects.clear()
	_slot_chips.clear()
	var avail := Loadout.available()
	picks = picks.filter(func(i: StringName) -> bool: return i in avail)
	for id in avail:
		_list.add_child(_build_card(id))
	_update_state()

func _build_card(id: StringName) -> Control:
	var d := load(Loadout.def_path(id)) as WeaponDef
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, 60)
	b.size_flags_vertical = SIZE_EXPAND_FILL
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.accessibility_name = "%s, %s" % [model_name(id), fire_mode(d)]
	b.tooltip_text = "Equip %s. Left and right change sights." % model_name(id)
	var h := HBoxContainer.new()
	h.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -10
	h.offset_top = 4
	h.offset_bottom = -4
	b.add_child(h)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(110, 0)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(pic)
	_thumb_rects[id] = pic
	var t := VBoxContainer.new()
	t.mouse_filter = MOUSE_FILTER_IGNORE
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.add_theme_constant_override("separation", -2)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	var nm := UiStyle.heading(model_name(id), 25, UiStyle.TEXT)
	nm.mouse_filter = MOUSE_FILTER_IGNORE
	t.add_child(nm)
	var cl := UiStyle.label(fire_mode(d), true, 17)
	cl.mouse_filter = MOUSE_FILTER_IGNORE
	t.add_child(cl)
	h.add_child(t)
	var chip := UiStyle.heading("", 19)
	chip.mouse_filter = MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(chip)
	_slot_chips[id] = chip
	b.pressed.connect(func() -> void: toggle(id))
	b.focus_entered.connect(func() -> void: _inspect(id))
	b.mouse_entered.connect(func() -> void:
		if b.is_inside_tree() and not b.has_focus():
			b.grab_focus())
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e.is_action_pressed("ui_left"):
			b.accept_event()
			cycle_optic(id, -1)
		elif e.is_action_pressed("ui_right"):
			b.accept_event()
			cycle_optic(id, 1))
	cards[id] = b
	_bake_thumb(id)
	return b

func _bake_thumb(id: StringName) -> void:
	if not is_inside_tree():
		return
	_thumbs[id] = Preview.bake_thumb(self, id, Vector2i(280, 120), _thumbs.get(id))
	(_thumb_rects[id] as TextureRect).texture = (_thumbs[id] as SubViewport).get_texture()

func _stat(label: String, value: String, frac: float) -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	col.add_child(row)
	var title := UiStyle.heading(label, 18, UiStyle.TEXT_DIM)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(title)
	row.add_child(UiStyle.heading(value, 24, UiStyle.TEXT))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = frac
	bar.custom_minimum_size.y = 5
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UiStyle.box(UiStyle.EDGE, UiStyle.EDGE, 0, 0, 0))
	bar.add_theme_stylebox_override("fill", UiStyle.box(UiStyle.ACCENT, UiStyle.ACCENT, 0, 0, 0))
	col.add_child(bar)
	return col

## Pick/unpick a weapon. A third pick drops the oldest one; unpicking below two is refused (exactly two are required).
func toggle(id: StringName) -> void:
	if not id in Loadout.available():
		return
	_inspect(id)
	if id in picks:
		_update_state()   # keep exactly two: pick another weapon to swap instead
		return
	picks.append(id)
	if picks.size() > 2:
		picks.pop_front()
	if picks.size() == 2:
		Loadout.set_slots(picks[0], picks[1])
	_update_state()

## Next (dir = 1) or previous (dir = -1) optic of a weapon, wrapping around.
func cycle_optic(id: StringName, dir := 1) -> void:
	var opts := Loadout.optics_for(id)
	if opts.is_empty():
		return
	var i := opts.find(Loadout.optic_of(id))
	_select_optic(id, opts[posmod(i + dir, opts.size())])

func _inspect(id: StringName) -> void:
	if not id in Loadout.available():
		return
	_inspected = id
	var parts := Progress.equipped(id)
	var d := Mods.apply(Loadout.def_for(id), parts)
	bench_button.text = "WORKBENCH   %d/%d" % [parts.size(), Mods.MAX_EQUIPPED]
	if is_inside_tree() and cards.has(id):
		bench_button.focus_neighbor_bottom = bench_button.get_path_to(cards[id])
		var first := _list.get_child(0) as Button
		first.focus_neighbor_top = first.get_path_to(bench_button)
	_name_big.text = model_name(id)
	_class_label.text = fire_mode(d)
	_burst.visible = d.burst_size > 1 or d.brace_shots > 0 or id == &"dmr"
	if d.burst_size > 1:
		_burst.text = burst_rates(d)
	elif d.brace_shots > 0:
		_burst.text = "Full auto   /   Stand still and aim to tighten sustained fire."
	elif id == &"dmr":
		_burst.text = "Semi-auto   /   Pause between shots for precise follow-ups."
	if is_inside_tree():
		_preview.inspect(id)
	for c in _stat_box.get_children():
		_stat_box.remove_child(c)
		c.queue_free()
	var damage := "%d × %d" % [d.pellets, d.damage] if d.pellets > 1 else "%d" % d.damage
	var rpm := 60.0 / maxf(d.fire_interval, 0.01)
	_stat_box.add_child(_stat("DAMAGE", damage, d.damage * d.pellets / 160.0))
	_stat_box.add_child(_stat("BURST RPM" if d.burst_size > 1 else "RPM", "%d" % roundi(rpm), rpm / 900.0))
	_stat_box.add_child(_stat("RANGE", "%d m" % d.range_m, d.range_m / 400.0))
	_stat_box.add_child(_stat("MAG", str(d.mag_size), d.mag_size / 60.0))
	_update_optic_row()
	_update_state()

func _select_optic(id: StringName, optic: StringName) -> void:
	Loadout.set_optic(id, optic)
	if id != _inspected:
		_inspect(id)
	else:
		if is_inside_tree():
			_preview.inspect(id)
		_update_optic_row()
	_bake_thumb(id)
	_update_state()

func _update_optic_row() -> void:
	if _inspected == &"":
		return
	var opts := Loadout.optics_for(_inspected)
	var cur := Loadout.optic_of(_inspected)
	_optic_name.text = Loadout.OPTIC_NAMES.get(cur, "?")
	_optic_info.text = OPTIC_INFO.get(cur, "")
	_optic_count.text = "%d / %d" % [opts.find(cur) + 1, opts.size()] if opts.size() > 1 else "Only sight for this weapon"
	prev_button.disabled = opts.size() < 2
	next_button.disabled = opts.size() < 2

func optic_text(id: StringName) -> String:
	var opts := Loadout.optics_for(id)
	var n: String = Loadout.OPTIC_NAMES.get(Loadout.optic_of(id), "?")
	return "%s%s" % [n, "  >" if opts.size() > 1 else ""]

func _update_state() -> void:
	var ok := picks.size() == 2
	for id in cards:
		var b := cards[id] as Button
		var equipped: bool = id in picks
		var inspected: bool = id == _inspected
		b.set_pressed_no_signal(equipped)
		var bg := UiStyle.PREVIEW if inspected else UiStyle.PANEL_LIGHT
		var frame := UiStyle.box(bg, UiStyle.ACCENT if inspected else UiStyle.EDGE, 1, 2, 6)
		frame.border_width_left = 5 if inspected else 1
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, frame)
		b.add_theme_stylebox_override("focus", UiStyle.box(Color(UiStyle.INK, 0), UiStyle.ACCENT, 2, 2, 6))
		(_slot_chips[id] as Label).text = "SLOT %d" % (picks.find(id) + 1) if equipped else ""
	if _inspected != &"":
		var s := picks.find(_inspected)
		_slot_label.text = "EQUIPPED  SLOT %d" % (s + 1) if s >= 0 else "NOT EQUIPPED"
		_slot_label.add_theme_color_override("font_color", UiStyle.ACCENT if s >= 0 else UiStyle.TEXT_DIM)
	start_button.disabled = not ok
	_hint.text = "Choose two weapons" if not ok else "Slot 1 swaps first.    ← / →  Sights     ·     T / Pad X  Workbench"

func _on_start() -> void:
	if picks.size() != 2 or not Loadout.set_slots(picks[0], picks[1]):
		return
	if not Loadout.save():
		_hint.text = "Could not save this profile."
		return
	_original_slots.clear()
	start_pressed.emit()

func _unhandled_input(e: InputEvent) -> void:
	if is_instance_valid(bench):
		if e.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			bench.call("request_back")
		return
	if not visible:
		return
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_T) or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_X):
		get_viewport().set_input_as_handled()
		open_bench()
