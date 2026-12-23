class_name OptionsMenu
extends Control
## Options screen: Controls (remap), Camera, Crosshair and HUD, Video, Graphics, Audio. Built in code.
## Every option has a tooltip; every page has "Reset this page". Risky display changes (mode / monitor / resolution)
## are applied unsaved, then confirmed or auto-reverted in REVERT_SECONDS.

signal closed

const REVERT_SECONDS := 10.0
const LABEL_W := 320
const TAB_HELP := {
	"Controls": "Set hold or toggle behaviour, then scroll down to remap your controls.",
	"Camera": "Choose a controller curve, adjust mouse sensitivity, field of view and camera motion.",
	"Crosshair and HUD": "Preview your reticle and adjust the HUD, flash reduction and gore.",
	"Video": "Display changes revert after 10 seconds unless you confirm them.",
	"Graphics": "Pick a preset or tune individual effects. Changes apply immediately.",
	"Audio": "Set individual volume levels and reduce loud peaks with Night mode.",
	"Difficulty": "Standard runs count toward local rankings. Daily Push always uses Standard.",
	"About": "Read the credits and third-party licences."
}

var _tabs: TabContainer
var _status: Label
var _bind_buttons := {}          ## "action:slot" -> Button
var _listening := ""             ## "action:slot" while waiting for input
var _pending_pad := ""
var _waiting_for_release := false
var _content: CenterContainer
var _confirm: Control
var _confirm_label: Label
var _confirm_left := 0.0
var _pending_old := {}           ## key -> previous value, set while a confirm is pending
var _visit := {}
var _undo_pending := false
var _refresh_label: Label
var _next_refresh := 0
var _pages := {}                 ## tab name -> {box: VBoxContainer, build: Callable}
var preview: CrosshairPreview
var _desc: Label                 ## description of the hovered / focused option
var _credits: Control
var _save_warning: CenterContainer
var _retry: Button
var _close_after_save := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_content = CenterContainer.new()
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := Control.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.add_child(_content)
	var panel := PanelContainer.new()
	_content.add_child(panel)
	var fit := func() -> void:
		var vs := get_viewport_rect().size
		var scale_factor := clampf(minf(vs.x / 1040.0, vs.y / 600.0), 0.01, 1.0)
		frame.scale = Vector2.ONE * scale_factor
		frame.size = vs / scale_factor
		panel.custom_minimum_size = Vector2(clampf(frame.size.x * 0.82, 990.0, 1200.0), clampf(frame.size.y * 0.91, 540.0, 1000.0))
	fit.call()
	get_viewport().size_changed.connect(fit)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var title := UiStyle.masthead("OPTIONS", 40)
	_status = UiStyle.label("", false, 18)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", UiStyle.ACCENT)
	title.add_child(_status)
	col.add_child(title)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_tabs)
	_add_page("Controls", _build_controls)
	_add_page("Camera", _build_camera)
	_add_page("Crosshair and HUD", _build_hud)
	_add_page("Video", _build_video)
	_add_page("Graphics", _build_graphics)
	_add_page("Audio", _build_audio)
	_add_page("Difficulty", _build_difficulty)
	_add_page("About", _build_about)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 20)
	col.add_child(footer)
	_desc = UiStyle.label("", true, 18)
	_desc.custom_minimum_size.y = 48
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_desc)
	var undo := Button.new()
	undo.name = "RevertChanges"
	undo.text = "Revert changes"
	undo.custom_minimum_size = Vector2(192, 46)
	undo.tooltip_text = "Restore all settings and bindings from when you opened Options. Display changes require confirmation."
	undo.accessibility_description = undo.tooltip_text
	undo.mouse_entered.connect(_describe.bind(undo.tooltip_text))
	undo.focus_entered.connect(_describe.bind(undo.tooltip_text))
	undo.pressed.connect(_revert_visit)
	footer.add_child(undo)
	var back := Button.new()
	back.text = "Apply and back"
	back.custom_minimum_size = Vector2(192, 46)
	back.tooltip_text = "Keep your changes and return to the previous menu."
	back.accessibility_description = back.tooltip_text
	back.pressed.connect(request_close)
	footer.add_child(back)
	_tabs.tab_changed.connect(_page_help)
	GameSettings.changed.connect(_sync_preset)
	_build_confirm()
	_build_save_warning(frame)

func _page_help(index: int) -> void:
	if _listening != "":
		_stop_listening()
	_status.text = ""
	_desc.text = TAB_HELP.get(_tabs.get_tab_title(index), "")

func _sync_preset(key: StringName) -> void:
	if key == &"gfx_preset":
		var preset := _tabs.find_child("GraphicsPreset", true, false) as OptionButton
		if preset != null:
			preset.select(preset.get_item_index(int(GameSettings.get_value(key))))

func open() -> void:
	_visit = GameSettings.options_snapshot()
	_next_refresh = 0
	visible = true
	_page_help(_tabs.current_tab)
	_tabs.get_tab_bar().grab_focus()

func _revert_visit() -> void:
	if _visit.is_empty() or _confirm.visible or _save_warning.visible or not _listening.is_empty():
		return
	if GameSettings.options_snapshot() == _visit:
		_status.text = "No changes since opening Options."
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
	for page in _pages:
		if page != "About":
			_rebuild(page)
	_close_after_save = false
	_retry_save()
	if not _save_warning.visible:
		_status.text = "Settings and bindings restored."

func _build_save_warning(frame: Control) -> void:
	_save_warning = CenterContainer.new()
	_save_warning.name = "SaveWarning"
	_save_warning.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame.add_child(_save_warning)
	var panel := PanelContainer.new()
	_save_warning.add_child(panel)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 630
	rows.add_theme_constant_override("separation", 18)
	panel.add_child(rows)
	rows.add_child(UiStyle.masthead("SETTINGS NOT SAVED", 32, UiStyle.DANGER))
	var message := UiStyle.label("Your changes are active for this session. Check free space and write access to your profile, then retry.", true, 22)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(message)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	rows.add_child(actions)
	_retry = UiStyle.big_button("RETRY", _retry_save)
	UiStyle.primary(_retry)
	var skip := UiStyle.big_button("CLOSE WITHOUT SAVING", _close_options)
	for button in [_retry, skip]:
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(button)
	_save_warning.hide()

func _retry_save() -> void:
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
		_tabs.get_tab_bar().grab_focus()

func _close_options() -> void:
	_visit.clear()
	_save_warning.hide()
	_content.show()
	visible = false
	closed.emit()

func request_close() -> void:
	if _save_warning.visible:
		_save_warning.hide()
		_content.show()
		_status.text = "Changes active for this session only."
		_tabs.get_tab_bar().grab_focus()
		return
	if _confirm.visible:
		_revert_display()
		return
	if _listening != "":
		_stop_listening()
		return
	_close_after_save = true
	_retry_save()

# ---------- page scaffolding ----------
func _add_page(tab_name: String, builder: Callable) -> void:
	var sc := ScrollContainer.new()
	sc.name = tab_name
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	_tabs.add_child(sc)
	_pages[tab_name] = {"box": v, "build": builder}
	builder.call(v)

func _rebuild(tab_name: String) -> void:
	var p: Dictionary = _pages[tab_name]
	for c in p["box"].get_children():
		p["box"].remove_child(c)
		c.queue_free()
	p["build"].call(p["box"])

func _reset_button(v: Control, tab_name: String, cat: StringName, extra := Callable()) -> void:
	var b := Button.new()
	b.text = "Reset this page to defaults"
	b.tooltip_text = "Puts every option on this page back to its default. Other pages and key bindings are not touched."
	b.pressed.connect(func() -> void:
		if cat == &"video":
			# Preserve the raw native-resolution sentinel as well as the other page values.
			for key in GameSettings.CATEGORIES.video:
				_pending_old[key] = GameSettings._values[key]
			GameSettings.reset_category(cat, false)
			for key in GameSettings.RISKY_KEYS:
				if _pending_old[key] != GameSettings._values[key]:
					_confirm_display()
					return
			_pending_old.clear()
			GameSettings.save_settings()
		else:
			GameSettings.reset_category(cat)
		if extra.is_valid():
			extra.call()
		_rebuild(tab_name)
		_tabs.get_tab_bar().grab_focus.call_deferred()
		_status.text = "%s reset to defaults." % tab_name)
	v.add_child(HSeparator.new())
	v.add_child(b)

# ---------- helpers ----------
func _describe(t: String) -> void:
	if _desc != null:
		_desc.text = t

## Small dim section title inside a page.
func _section(parent: Control, text: String) -> void:
	var s := UiStyle.heading(text, 22)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 6)
	parent.add_child(pad)
	parent.add_child(s)

func _row(parent: Control, text: String, control: Control, tip := "") -> void:
	var h := HBoxContainer.new()
	var l := UiStyle.label(text)
	l.custom_minimum_size = Vector2(LABEL_W, 0)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(l)
	control.accessibility_name = text
	control.accessibility_description = tip
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	if tip != "":
		h.tooltip_text = tip
		l.tooltip_text = tip
		control.tooltip_text = tip
		h.mouse_entered.connect(_describe.bind("%s: %s" % [text, tip]))
		for c in [control] + control.find_children("*", "Control", true, false):
			if c.focus_mode != Control.FOCUS_NONE:
				c.focus_entered.connect(_describe.bind("%s: %s" % [text, tip]))
	parent.add_child(h)

func _slider(parent: Control, text: String, key: StringName, step := 0.01, fmt := "%.2f", tip := "") -> HSlider:
	var r: Vector2 = GameSettings.RANGES[key]
	var s := HSlider.new()
	s.min_value = r.x
	s.max_value = r.y
	s.step = step
	s.value = float(GameSettings.get_value(key))
	s.custom_minimum_size = Vector2(160, 28)
	var val := UiStyle.label(fmt % s.value, true)
	val.custom_minimum_size = Vector2(88, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s.value_changed.connect(func(v: float) -> void:
		GameSettings.set_value(key, v, false)
		val.text = fmt % v)
	s.drag_ended.connect(func(_c: bool) -> void: GameSettings.save_settings())
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	h.add_child(val)
	_row(parent, text, h, tip)
	return s

func _check(parent: Control, text: String, key: StringName, tip := "") -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = GameSettings.get_value(key) == true
	c.text = "On" if c.button_pressed else "Off"
	if DisplayApplier.unavailable(key):
		c.disabled = true
		c.text = "Unavailable"
		tip = "The light renderer has no such effect. Your saved setting is kept." if DisplayApplier.mobile() else "Unavailable in Compatibility mode. Your saved setting is preserved."
	c.toggled.connect(func(on: bool) -> void:
		c.text = "On" if on else "Off"
		GameSettings.set_value(key, on))
	_row(parent, text, c, tip)
	return c

## Dropdown bound to an int setting (item index = value).
func _choice(parent: Control, text: String, key: StringName, items: Array, tip := "", after := Callable()) -> OptionButton:
	var o := OptionButton.new()
	for n in items:
		o.add_item(str(n))
	o.selected = clampi(int(GameSettings.get_value(key)), 0, items.size() - 1)
	if DisplayApplier.unavailable(key):
		o.disabled = true
		tip = "The light renderer has no such effect. Your saved setting is kept." if DisplayApplier.mobile() else "Unavailable in Compatibility mode. Your saved setting is preserved."
	o.item_selected.connect(func(i: int) -> void:
		GameSettings.set_value(key, i)
		if after.is_valid():
			after.call(i))
	_row(parent, text, o, tip)
	return o

## Hold / Toggle dropdown for a *_toggle bool setting.
func _mode(parent: Control, text: String, key: StringName, tip: String) -> void:
	var o := OptionButton.new()
	o.add_item("Hold")
	o.add_item("Toggle")
	o.selected = 1 if GameSettings.get_value(key) == true else 0
	o.item_selected.connect(func(i: int) -> void: GameSettings.set_value(key, i == 1))
	_row(parent, text, o, tip)

# ---------- controls ----------
func _build_controls(v: VBoxContainer) -> void:
	_bind_buttons.clear()
	_section(v, "ACTION MODES")
	_mode(v, "Sprint", &"sprint_toggle", "Hold: sprint while the key is down. Toggle: press once to start, again to stop.")
	_mode(v, "Aim down sights", &"ads_toggle", "Hold: aim while the key is down. Toggle: press once to aim, again to lower the weapon.")
	_mode(v, "Crouch", &"crouch_toggle", "Hold: crouch while the key is down. Toggle: press once to crouch, again to stand.")
	_check(v, "Auto-sprint", &"auto_sprint", "Sprint automatically while moving forward. Crouching, aiming or stopping interrupts it.")
	_check(v, "Show first-minute hints", &"hints", "Short tips for hook, kick, grenades, barrels and glass, each shown once in your first minute.")
	var rh := Button.new()
	rh.text = "Show hints again"
	rh.tooltip_text = "Forgets which hints you have already seen."
	rh.pressed.connect(func() -> void:
		GameSettings.set_value(&"hints_seen", 0)
		_status.text = "Hints will show again.")
	v.add_child(rh)
	_section(v, "ASSISTS")
	var steps := ["Off", "Low", "Normal", "High"]
	_choice(v, "Hazard magnet", &"hazard_magnet", steps, "Kicked and hooked enemies curve into nearby hazards.").name = "HazardMagnet"
	_choice(v, "Hook assist", &"hook_assist", steps, "The hook grabs what you narrowly missed.").name = "HookAssist"
	_check(v, "Zombie minimap", &"zombie_minimap", "Small map in the top-left corner in Zombie: zones, doors, zombies and your partner.")
	_section(v, "KEY BINDINGS")
	var bind_help := UiStyle.label("Choose a slot and press a control. Repeat a used controller input to swap. Delete clears a spare key. Esc or Start cancels.", true, 18)
	bind_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bind_help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_help.custom_minimum_size = Vector2(200, 0)
	v.add_child(bind_help)
	for a in Keybinds.actions():
		var h := HBoxContainer.new()
		var l := UiStyle.label({&"combat_roll": "Roll and reload", &"grapple": "Hook (pull / swing)", &"weapon_pickup": "Swap weapon", &"ads": "Aim down sights", &"grenade": "Throw grenade", &"weapon_prev": "Previous weapon", &"weapon_next": "Next weapon"}.get(a, String(a).capitalize()))
		l.custom_minimum_size = Vector2(190, 0)
		h.add_child(l)
		for slot in Keybinds.MAX_SLOTS + 1:
			var b := Button.new()
			b.custom_minimum_size = Vector2(110, 40)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.tooltip_text = "Controller slot. Start pauses. Right-stick movement aims. R3 is the stick button." if slot == Keybinds.MAX_SLOTS else "Keyboard or mouse slot. To swap actions, reassign a filled slot."
			if a == &"combat_roll":
				b.tooltip_text = "Roll in your movement direction and reload from reserves. Ready again in 6 seconds."
			elif a == &"grenade":
				b.tooltip_text = "Throw a grenade in the direction you aim. Ready again in 12 seconds."
			b.accessibility_name = "%s, %s" % [l.text, ["primary", "secondary", "controller"][slot]]
			b.focus_entered.connect(_describe.bind(b.tooltip_text))
			b.mouse_entered.connect(_describe.bind(b.tooltip_text))
			var id := "%s:%d" % [a, slot]
			b.pressed.connect(_start_listening.bind(id))
			_bind_buttons[id] = b
			h.add_child(b)
		var r := Button.new()
		r.text = "Reset"
		r.pressed.connect(func() -> void:
			Keybinds.reset_action(a)
			_refresh_binds()
			GameSettings.save_settings())
		h.add_child(r)
		v.add_child(h)
	var ra := Button.new()
	ra.text = "Reset all bindings"
	ra.tooltip_text = "Restore all keyboard, mouse and controller bindings."
	ra.pressed.connect(func() -> void:
		Keybinds.reset_all()
		_refresh_binds()
		GameSettings.save_settings()
		_status.text = "Bindings reset to defaults.")
	v.add_child(ra)
	_refresh_binds()
	_reset_button(v, "Controls", &"controls")

func _refresh_binds() -> void:
	for id in _bind_buttons:
		var parts: PackedStringArray = id.split(":")
		var codes := Keybinds.get_bindings(StringName(parts[0]))
		var slot := int(parts[1])
		if slot >= Keybinds.MAX_SLOTS:
			var pad := Keybinds.get_pad_binding(StringName(parts[0]))
			_bind_buttons[id].text = Keybinds.label(pad) if pad != "" else "-"
			continue
		_bind_buttons[id].text = Keybinds.label(codes[slot]) if slot < codes.size() else "-"

func _start_listening(id: String) -> void:
	_pending_pad = ""
	_waiting_for_release = false
	_listening = id
	_bind_buttons[id].text = "Press controller" if int(id.split(":")[1]) >= Keybinds.MAX_SLOTS else "Press key or mouse"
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

# ---------- camera ----------
func _build_camera(v: VBoxContainer) -> void:
	_section(v, "CONTROLLER")
	var curve := _choice(v, "Right-stick response", &"pad_curve_mode", ["Standard (Exponential)", "Linear"],
		"Standard softens small inputs and boosts full turns. Linear follows the stick directly after the deadzone.")
	curve.name = "PadResponse"
	var help := UiStyle.label("", true, 17)
	help.name = "PadResponseHelp"
	var explain := func(i: int) -> void:
		help.text = "Direct turns beyond the deadzone. No smoothing or edge boost." if i == 1 else "Fine control near centre. Hold the stick at the edge for faster turns."
	explain.call(curve.selected)
	curve.item_selected.connect(explain)
	v.add_child(help)
	_slider(v, "Controller look speed", &"pad_sensitivity", 0.05, "%.2fx", "Turn speed for the right stick. Applies to both response curves.").name = "PadSpeed"
	_slider(v, "Controller ADS multiplier", &"pad_ads_sensitivity", 0.01, "%.2fx", "Right-stick speed while aiming. A value of 1 keeps the base look speed before scope zoom.").name = "PadADS"
	_slider(v, "Controller scope multiplier", &"pad_scope_sensitivity", 0.05, "%.2fx", "Adjust right-stick speed through magnified optics only. Stacks with ADS and the scope's zoom.").name = "PadScope"
	_slider(v, "Controller vibration", &"pad_vibration", 0.05, "%.2f", "Shot feedback on the last controller used. Set to zero for no vibration.")
	_slider(v, "Right-stick deadzone", &"pad_deadzone", 0.01, "%.2f", "Radial deadzone. Increase only until the camera stops drifting. 0.14 ignores the inner 14 percent.").name = "PadDeadzone"
	_slider(v, "Movement deadzone", &"pad_move_deadzone", 0.01, "%.2f", "Raise this if you walk while the left stick is centred. A value of 0.20 ignores the inner 20 percent.").name = "PadMoveDeadzone"
	_check(v, "Controller aim assist", &"aim_assist_pad", "Help tracking nearby targets. Independent of controller response.")
	_section(v, "MOUSE AND VIEW")
	_slider(v, "Mouse sensitivity", &"sensitivity", 0.01, "%.2f", "How far the view turns per mouse movement.")
	_slider(v, "Mouse ADS multiplier", &"ads_sensitivity", 0.01, "%.2fx", "Extra mouse sensitivity multiplier while aiming down sights.")
	_slider(v, "Mouse scope multiplier", &"scope_sensitivity", 0.05, "%.2fx", "Adjust mouse speed through magnified optics only. Stacks with ADS and the scope's zoom.").name = "MouseScope"
	_check(v, "Unbuffered mouse input", &"unbuffered_mouse", "Process individual motion events instead of combining them each frame. Can increase CPU use at high polling rates.")
	_check(v, "Invert Y axis", &"invert_y", "Reverse vertical looking for both mouse and controller.")
	_slider(v, "Field of view", &"fov", 1.0, "%.0f", "Horizontal field of view in degrees. Higher sees more but shrinks distant targets.")
	_slider(v, "Viewmodel FOV", &"viewmodel_fov", 1.0, "%.0f", "Field of view of the weapon and hands only. Higher pushes the weapon away from the camera.")
	_section(v, "MOTION EFFECTS (master multiplies the four below)")
	_slider(v, "All motion effects", &"motion_scale", 0.01, "%.2f", "Master strength of every effect below. 0 turns them all off.")
	_slider(v, "Head bob", &"bob_scale", 0.01, "%.2f", "Camera and weapon sway while walking and running.")
	_slider(v, "Camera tilt", &"tilt_scale", 0.01, "%.2f", "Roll of the camera while sliding, wall-running and strafing.")
	_slider(v, "Screen shake", &"shake_scale", 0.01, "%.2f", "Shake from explosions, landings and impacts.")
	_slider(v, "FOV kick", &"fov_kick_scale", 0.01, "%.2f", "How much the field of view widens while sprinting and at high speed.")
	_check(v, "Speed FOV kick", &"speed_fov", "Allow the field of view to widen with speed at all.")
	_section(v, "AIM ASSIST")
	_check(v, "Aim assist (off by default)", &"aim_assist", "A gentle pull toward targets near the crosshair.")
	_slider(v, "Aim assist strength", &"aim_assist_strength", 0.01, "%.2f", "How strongly aim assist pulls.")
	_reset_button(v, "Camera", &"camera")

# ---------- crosshair and HUD ----------
func _build_hud(v: VBoxContainer) -> void:
	preview = CrosshairPreview.new()
	preview.custom_minimum_size = Vector2(0, 150)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.tooltip_text = "Live preview on a bright and a dark background."
	v.add_child(preview)
	_section(v, "CROSSHAIR")
	_choice(v, "Crosshair style", &"crosshair_style", CrosshairPainter.STYLE_NAMES,
		"Off hides the hip-fire crosshair. Scopes and hitmarkers keep their own settings.")
	_slider(v, "Size", &"crosshair_size", 1.0, "%.0f", "Length of each arm (or circle radius).")
	_slider(v, "Gap", &"crosshair_gap", 1.0, "%.0f", "Empty space around the centre.")
	_slider(v, "Thickness", &"crosshair_thickness", 1.0, "%.0f", "Line thickness in pixels.")
	_slider(v, "Opacity", &"crosshair_opacity", 0.01, "%.2f", "Transparency of the crosshair.")
	_check(v, "Outline", &"crosshair_outline", "Dark outline so the crosshair stays readable on any background.")
	var cp := ColorPickerButton.new()
	cp.color = GameSettings.get_value(&"crosshair_color")
	cp.custom_minimum_size = Vector2(120, 36)
	cp.edit_alpha = false
	cp.color_changed.connect(func(c: Color) -> void: GameSettings.set_value(&"crosshair_color", c))
	_row(v, "Color", cp, "Crosshair colour.")
	_section(v, "HITMARKER")
	_check(v, "Hitmarker", &"hitmarker", "Show an X on hit, even when the crosshair is off.")
	_slider(v, "Hitmarker size", &"hitmarker_size", 0.05, "%.2f", "Scale of the hitmarker.")
	_slider(v, "Hitmarker opacity", &"hitmarker_opacity", 0.01, "%.2f", "Transparency of the hitmarker.")
	_check(v, "Coloured head / kill markers", &"hitmarker_kill_color", "Orange for headshots, red for kills. Off keeps every hitmarker white.")
	_section(v, "HUD")
	_slider(v, "HUD scale", &"hud_scale", 0.05, "%.2f", "Size of health, ammo and the pop-up texts.")
	_check(v, "Kill feed", &"kill_feed", "List of recent kills in the top-right corner.")
	_check(v, "Damage direction", &"damage_indicator", "Red arcs around the crosshair that point to whoever hit you.")
	_check(v, "FPS counter", &"fps_counter", "Small frame-rate readout in the top-left corner.")
	_check(v, "Flash reduction", &"flash_reduction", "Removes the low-health pulse and tones down bright flashes.")
	_choice(v, "Colorblind filter", &"colorblind", ["Off", "Deuteranopia (green)", "Protanopia (red)", "Tritanopia (blue)"],
		"Shifts game colours so red/green or blue/yellow differences stay visible.")
	_section(v, "ONLINE PARTNER")
	_check(v, "Partner name tag", &"name_tags", "Name above your partner and an arrow when he is off-screen. The revive marker always shows.")
	_slider(v, "Name tag size", &"name_tag_size", 0.05, "%.2f", "Size of the name tag, the arrow and the revive marker.")
	_section(v, "ACCESSIBILITY AND CONTENT")
	var intensity := _slider(v, "Gore intensity", &"gore", 0.01, "%.2f", "Blood, impact effects and dismemberment. Set to 0 to turn all gore off.")
	var pro := _check(v, "Gore Pro Max", &"gore_pro_max",
		"At 0.75 or higher, adds directional spray and trails. Laptop and crowds reduce effects. In multiplayer only you see your setting. Damage stays the same.")
	pro.name = "GoreProMax"
	var sync_gore := func(_value: Variant) -> void:
		pro.text = "Off"
		if pro.button_pressed:
			pro.text = "On" if intensity.value >= 0.75 else "On  ·  Inactive below 0.75"
	intensity.value_changed.connect(sync_gore)
	pro.toggled.connect(sync_gore)
	sync_gore.call(intensity.value)
	_reset_button(v, "Crosshair and HUD", &"hud")

func _build_difficulty(v: VBoxContainer) -> void:
	var preset := OptionButton.new()
	preset.name = "DifficultyPreset"
	for preset_name in GameSettings.DIFFICULTY_NAMES:
		preset.add_item(preset_name)
	preset.set_item_disabled(3, true)
	preset.select(GameSettings.difficulty_preset())
	preset.item_selected.connect(func(id: int) -> void:
		GameSettings.apply_difficulty(id)
		_rebuild("Difficulty")
		v.find_child("DifficultyPreset", true, false).grab_focus.call_deferred())
	_row(v, "Preset", preset, "Adjust any multiplier for a custom challenge. Standard sets every value to 1.")
	var note := UiStyle.label("Keep Standard for the whole run to enter the leaderboard. Daily Push always uses Standard.", true, 18)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	_section(v, "ENEMIES")
	var rows := [
		["Enemy density", "Number of enemies per encounter."],
		["Accuracy", "How precisely enemies aim."],
		["Movement speed", "How fast enemies close the distance."],
		["Aggression", "How quickly enemies press the attack."],
		["Damage taken", "Amount of incoming damage."],
		["Health regeneration", "How fast health returns after avoiding damage."],
		["Ammo supply", "How much ammunition you recover."],
	]
	for i in rows.size():
		if i == 4:
			_section(v, "PLAYER HEALTH AND SUPPLIES")
		var slider := _slider(v, rows[i][0], GameSettings.CATEGORIES.difficulty[i], 0.05, "%.2fx", rows[i][1])
		slider.value_changed.connect(func(_value: float) -> void: preset.select(GameSettings.difficulty_preset()))
	_reset_button(v, "Difficulty", &"difficulty")

# ---------- about ----------
func _build_about(v: VBoxContainer) -> void:
	_section(v, "ABOUT")
	v.add_child(UiStyle.label(UiStyle.PRODUCT_NAME + "   /   Made with Godot Engine", false, 20))
	var cr := Button.new()
	cr.text = "Credits and licences"
	cr.custom_minimum_size = Vector2(0, 46)
	cr.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cr.tooltip_text = "Authors and licences of the third-party art, audio and fonts."
	cr.pressed.connect(open_credits)
	cr.mouse_entered.connect(_describe.bind("Credits and licences: authors and licences of the third-party art, audio and fonts."))
	cr.focus_entered.connect(_describe.bind("Credits and licences: authors and licences of the third-party art, audio and fonts."))
	v.add_child(cr)
	_section(v, "NETWORK AND PRIVACY")
	for text in [
		"Each session checks public releases on GitHub once in the background. GitHub receives your IP address. This request sends no saved progress or player name. Open the release page yourself to download an update.",
		"Private matches use an invite code. The lobby and connection services receive network addresses. Your partner sees your display name and may see your IP address over a direct connection. Share codes only with trusted players.",
		"Solo modes work offline. Settings, custom routes and progress are stored on this PC."
	]:
		var description := UiStyle.label(text, true, 20)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(description)

## Shows the credits as an overlay inside the options (created on first use).
func open_credits() -> void:
	if _credits == null:
		_credits = (load("res://game/ui/credits_screen.tscn") as PackedScene).instantiate() as Control
		_credits.visible = false
		_credits.connect("closed", func() -> void:
			_content.show()
			_tabs.get_tab_bar().grab_focus())
		add_child(_credits)
	_content.hide()
	_credits.call("open")

# ---------- audio ----------
func _build_audio(v: VBoxContainer) -> void:
	_slider(v, "Master volume", &"vol_master", 0.01, "%.2f", "Overall volume.")
	_slider(v, "Weapons", &"vol_weapons", 0.01, "%.2f", "Gunshots, reloads and weapon handling.")
	_slider(v, "Enemies", &"vol_enemies", 0.01, "%.2f", "Voices, footsteps and weapons of enemies.")
	_slider(v, "Effects (SFX)", &"vol_sfx", 0.01, "%.2f", "Explosions, impacts, movement and environment.")
	_slider(v, "Environment", &"vol_ambience", 0.01, "%.2f", "Room tone, distant machinery, drips and wind.")
	_slider(v, "Interface", &"vol_ui", 0.01, "%.2f", "Menu clicks and skillshot chimes.")
	if AudioDirector.music.enabled:
		_slider(v, "Music", &"vol_music", 0.01, "%.2f", "Music volume.")
	_check(v, "Mono audio", &"mono_audio", "Send the same audio to both ears. Directional stereo cues are disabled.")
	_check(v, "Night mode", &"night_mode", "Compresses the sound: explosions get quieter, quiet cues louder. Good for late sessions.")
	_check(v, "Background audio", &"background_audio", "Keep game audio playing when another window has focus.")
	_reset_button(v, "Audio", &"audio")

# ---------- video ----------
func _build_video(v: VBoxContainer) -> void:
	_session_notice(v)
	_section(v, "DISPLAY")
	var mode := OptionButton.new()
	for n in ["Windowed", "Borderless", "Exclusive fullscreen"]:
		mode.add_item(n)
	mode.selected = int(GameSettings.get_value(&"window_mode"))
	mode.item_selected.connect(func(i: int) -> void: _risky(&"window_mode", i))
	_row(v, "Window mode", mode, "Window or fullscreen type. You get 10 seconds to confirm, otherwise it reverts.")
	var mon := OptionButton.new()
	var n_screens := 1 if DisplayApplier.headless() else DisplayServer.get_screen_count()
	for i in n_screens:
		mon.add_item("Monitor %d" % (i + 1))
	mon.selected = clampi(int(GameSettings.get_value(&"monitor")), 0, n_screens - 1)
	mon.item_selected.connect(func(i: int) -> void: _risky(&"monitor", i))
	_row(v, "Monitor", mon, "Which screen the game uses. Needs confirmation.")
	_refresh_label = UiStyle.label("", true, 20)
	_refresh_label.name = "MonitorRefresh"
	_row(v, "Current refresh rate", _refresh_label, "Reported by the screen currently displaying the game. The FPS cap is separate.")
	_update_refresh()
	var res := OptionButton.new()
	var list := DisplayApplier.resolutions(int(GameSettings.get_value(&"monitor")))
	var cur: Vector2i = GameSettings.get_value(&"resolution")
	if not cur in list:
		list.append(cur)
	for r in list:
		res.add_item("%d x %d" % [r.x, r.y])
	res.selected = list.find(cur)
	res.item_selected.connect(func(i: int) -> void: _risky(&"resolution", list[i]))
	_row(v, "Resolution", res, "Window size. Needs confirmation.")
	_section(v, "IMAGE AND FRAME RATE")
	_check(v, "Post-processing", &"post_processing", "Colour grading, vignette and screen effects. Turn off for a plain image.")
	var cap := OptionButton.new()
	for c in DisplayApplier.FPS_CAPS:
		cap.add_item("Unlimited" if c == 0 else "%d FPS" % c)
	cap.selected = DisplayApplier.FPS_CAPS.find(int(GameSettings.get_value(&"fps_cap")))
	cap.item_selected.connect(func(i: int) -> void: GameSettings.set_value(&"fps_cap", DisplayApplier.FPS_CAPS[i]))
	_row(v, "FPS cap", cap, "Limits frames per second. Unlimited gives the lowest input delay but runs the GPU hot.")
	_check(v, "VSync", &"vsync", "Locks frames to the monitor refresh. Removes tearing, adds some input delay.")
	_reset_button(v, "Video", &"video")

func _update_refresh() -> void:
	_next_refresh = Time.get_ticks_msec() + 1000
	var hz := -1.0
	if not DisplayApplier.headless():
		var monitor := DisplayServer.window_get_current_screen()
		if monitor >= 0 and monitor < DisplayServer.get_screen_count():
			hz = DisplayServer.screen_get_refresh_rate(monitor)
	_refresh_label.text = "%.2f Hz" % hz if is_finite(hz) and hz > 0 else "Unavailable"

# ---------- graphics ----------
func _session_notice(v: VBoxContainer) -> void:
	if GameSettings.laptop_session():
		v.add_child(UiStyle.heading("LAPTOP SESSION    /    Video and graphics changes last until exit.", 21))

## Which renderer the next start uses. A wrong automatic choice is undone here, in both directions.
func _renderer_row(v: VBoxContainer) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var pick := OptionButton.new()
	pick.name = "Renderer"
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for n in ["Automatic (light)" if DisplayApplier.weak_gpu() else "Automatic (full)", "Full", "Light"]:
		pick.add_item(n)
	pick.select(int(GameSettings.get_value(&"gfx_renderer")))
	var again := Button.new()
	again.name = "RestartRenderer"
	again.text = "Restart now"
	again.visible = DisplayApplier.store_renderer(pick.selected)
	again.pressed.connect(func() -> void:
		GameSettings.save_settings()
		OS.set_restart_on_exit(true, OS.get_cmdline_args())
		get_node("/root/AudioDirector").quit_game())
	pick.item_selected.connect(func(i: int) -> void:
		GameSettings.set_value(&"gfx_renderer", i)
		again.visible = DisplayApplier.store_renderer(i))
	box.add_child(pick)
	box.add_child(again)
	_row(v, "Renderer", box, "Light is made for laptops without a graphics card: same game, fewer lighting effects. Changes apply after a restart. Running now: %s." % ("Light" if DisplayApplier.mobile() else "Full"))

func _build_graphics(v: VBoxContainer) -> void:
	_session_notice(v)
	if DisplayApplier.compatibility():
		v.add_child(UiStyle.label("Compatibility renderer   /   Use MSAA for edge smoothing. Unsupported effects are disabled.", true, 17))
	var pre := OptionButton.new()
	pre.name = "GraphicsPreset"
	for id in GameSettings.PRESET_ORDER:
		pre.add_item(GameSettings.PRESET_NAMES[id], id)
	pre.select(pre.get_item_index(int(GameSettings.get_value(&"gfx_preset"))))
	pre.item_selected.connect(func(i: int) -> void:
		GameSettings.apply_preset(pre.get_item_id(i))
		_rebuild("Graphics")
		_tabs.get_tab_bar().grab_focus.call_deferred())
	_row(v, "Preset", pre, "Laptop targets integrated graphics with 75% render scale and no shadows. Manual changes switch to Custom.")
	_renderer_row(v)
	v.add_child(UiStyle.heading("UPSCALING AND ANTI-ALIASING", 22, UiStyle.TEXT_DIM))
	var up := OptionButton.new()
	for n in ["Off", "AMD FSR 1.0", "AMD FSR 2.2"]:
		up.add_item(n)
	for n in ["NVIDIA DLSS (not available)", "Intel XeSS (not available)"]:
		up.add_item(n)
		up.set_item_disabled(up.item_count - 1, true)
	up.select(int(GameSettings.get_value(&"gfx_upscaler")))
	up.item_selected.connect(func(i: int) -> void: GameSettings.set_value(&"gfx_upscaler", i))
	_row(v, "Upscaler", up, "Compatibility mode uses bilinear scaling." if DisplayApplier.compatibility() else "Upscale a lower 3D resolution. FSR 2 also smooths edges.")
	_slider(v, "Render scale (3D)", &"render_scale", 0.05, "%.2f", "Resolution of the 3D image relative to the window. Lower is faster; combine with an upscaler.")
	var aa := _choice(v, "Anti-aliasing", &"gfx_aa", ["Off", "FXAA", "TAA", "FSR 2 native", "SMAA"],
		"FXAA: cheapest. SMAA: sharper edge smoothing. TAA: smoothest, slightly soft. FSR 2 native: FSR 2 as AA at full resolution.")
	if DisplayApplier.mobile():
		aa.set_item_disabled(2, true)
		aa.set_item_disabled(3, true)
		up.set_item_disabled(2, true)
	if DisplayApplier.compatibility():
		for control in [aa, up]:
			control.select(0)
			control.disabled = true
			control.tooltip_text = "Unavailable in Compatibility mode. Use MSAA for edge smoothing."
	_choice(v, "MSAA", &"gfx_msaa", ["Off", "2x", "4x", "8x"], "Multisampling on geometry edges. Expensive at high levels.")
	_slider(v, "Sharpening", &"gfx_sharpen", 0.05, "%.2f", "Sharpens the image, useful with TAA or a lowered render scale.")
	v.add_child(UiStyle.heading("LIGHTING AND SHADOWS", 22, UiStyle.TEXT_DIM))
	_choice(v, "Shadow quality", &"gfx_shadows", ["Off", "Low", "Medium", "High"], "Shadow resolution and softness.")
	_check(v, "Figure shadows", &"gfx_figure_shadows", "With shadow quality Off, people and infected still cast one simple shadow. Very cheap.")
	_slider(v, "Shadow distance", &"gfx_shadow_distance", 10.0, "%.0f m", "How far away shadows are drawn.")
	_check(v, "Contact shadows", &"gfx_contact_shadows", "Tighter shadow detail where objects touch the ground.")
	# The flat ambient shade replaces it, see PostFx. No dead switch.
	if not (load("res://game/fx/data/profile_hall.tres") as FxProfile).flat_shade:
		_check(v, "Global illumination (SDFGI)", &"gfx_sdfgi", "Real-time bounce light. Very expensive, Ultra only by default.")
	_check(v, "Indirect light (SSIL)", &"gfx_ssil", "Screen-space light bounce between surfaces.")
	_check(v, "Ambient occlusion (SSAO)", &"gfx_ssao", "Soft contact shadows in corners and creases.")
	_choice(v, "SSAO quality", &"gfx_ssao_quality", ["Very low", "Low", "Medium", "High"], "Sample count of the ambient occlusion.")
	_check(v, "Reflections (SSR)", &"gfx_ssr", "Screen-space reflections on shiny floors and metal.")
	_choice(v, "SSR quality", &"gfx_ssr_quality", ["Very low", "Low", "Medium", "High"], "Ray steps of the reflections.")
	_check(v, "Reflection probes", &"gfx_reflections", "Local reflections from probes in the halls.")
	_check(v, "Volumetric fog", &"gfx_volfog", "Haze in the halls.")
	_choice(v, "Fog quality", &"gfx_fog_quality", ["Low", "Medium", "High"], "Resolution of the volumetric fog.")
	_check(v, "Light shafts", &"gfx_light_shafts", "Visible beams from lamps and windows.")
	v.add_child(UiStyle.heading("DETAIL", 22, UiStyle.TEXT_DIM))
	_choice(v, "Texture quality", &"gfx_texture_quality", ["Low", "Medium", "High"], "Sharpness of textures at a distance.")
	_choice(v, "Anisotropic filtering", &"gfx_anisotropy", ["Off", "2x", "4x", "8x", "16x"], "Keeps floors and walls sharp at steep angles. Nearly free.")
	_slider(v, "Level of detail bias", &"gfx_lod_bias", 0.05, "%.2f", "Lower keeps full detail further away. Higher is faster.")
	_slider(v, "View distance", &"gfx_view_distance", 20.0, "%.0f m",
		"How far the camera draws the world, including through scopes. Lower values can hide distant targets. Weapon range is unchanged.")
	_slider(v, "Particle density", &"gfx_particles", 0.05, "%.2f", "Amount of sparks, dust and smoke.")
	_slider(v, "Decal budget", &"gfx_decals", 8.0, "%.0f", "How many bullet holes and scorch marks stay visible.")
	v.add_child(UiStyle.heading("POST-PROCESSING", 22, UiStyle.TEXT_DIM))
	_check(v, "Bloom", &"gfx_bloom", "Glow around bright lights.")
	_check(v, "Motion blur", &"gfx_motion_blur", "Blur while turning fast. Off by default.")
	_slider(v, "Motion blur strength", &"gfx_motion_blur_strength", 0.05, "%.2f", "How strong the motion blur is.")
	_check(v, "Depth of field", &"gfx_dof", "Blurs the distance while aiming.")
	_slider(v, "Chromatic aberration", &"gfx_chromatic", 0.05, "%.2f", "Colour fringing at the screen edges.")
	_slider(v, "Vignette", &"gfx_vignette", 0.05, "%.2f", "Darker screen corners.")
	_slider(v, "Film grain", &"gfx_grain", 0.005, "%.3f", "Fine noise over the image. 0 removes it.")
	_check(v, "Screen effects", &"gfx_screen_fx", "Hit pulse, low-health vignette and impact distortion. Off keeps the image clean.")
	v.add_child(UiStyle.heading("CALIBRATION", 22, UiStyle.TEXT_DIM))
	var strip := _gamma_strip()
	v.add_child(strip)
	var brightness := _slider(v, "Brightness", &"gfx_brightness", 0.01, "%.2f", "Keep the last two bright patches distinct. Enable post-processing on the Video page to apply brightness.")
	var gamma := _slider(v, "Gamma", &"gfx_gamma", 0.01, "%.2f", "Adjust mid-tones until the first grey patch is just visible against black.")
	for control in [brightness, gamma]:
		control.value_changed.connect(_paint_strip.bind(strip))
	_reset_button(v, "Graphics", &"graphics")

## Fixed black and white references surround the calibrated steps.
const GREY_STEPS := [0.0, 0.035, 0.075, 0.15, 0.3, 0.5, 0.75, 0.93, 1.0]
func _gamma_strip() -> Control:
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 2)

	for i in GREY_STEPS.size():
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(24, 40)
		r.size_flags_horizontal = SIZE_EXPAND_FILL
		strip.add_child(r)
	_paint_strip(0.0, strip)
	return strip

func _paint_strip(_value: float, strip: Control) -> void:
	var b := float(GameSettings.get_value(&"gfx_brightness"))
	var g := float(GameSettings.get_value(&"gfx_gamma"))
	for i in strip.get_child_count():
		var x: float = GREY_STEPS[i]
		if i > 0 and i < GREY_STEPS.size() - 1:
			x = pow(clampf(x * (1.0 + b), 0.0, 1.0), 1.0 / g)
		(strip.get_child(i) as ColorRect).color = Color(x, x, x)

## Applies a risky display change unsaved and starts the confirm countdown.
func _risky(key: StringName, value: Variant) -> void:
	if not _pending_old.has(key):
		_pending_old[key] = GameSettings._values[key]
	GameSettings.set_value(key, value, false)
	_confirm_display()

func _confirm_display() -> void:
	_confirm_left = REVERT_SECONDS
	_content.hide()
	_confirm.visible = true
	tick(0.0)
	var keep := _confirm.find_child("Keep", true, false) as Button
	var revert := _confirm.find_child("Revert", true, false) as Button
	keep.text = "Undo all changes" if _undo_pending else "Keep changes"
	revert.text = "Cancel undo" if _undo_pending else "Revert"
	keep.grab_focus()

func _build_confirm() -> void:
	_confirm = Control.new()
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(center)
	var p := PanelContainer.new()
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UiStyle.masthead("DISPLAY", 32))
	_confirm_label = UiStyle.label("")
	v.add_child(_confirm_label)
	var h := HBoxContainer.new()
	var keep := Button.new()
	keep.name = "Keep"
	keep.text = "Keep changes"
	UiStyle.primary(keep)
	keep.pressed.connect(_keep_display)
	var rev := Button.new()
	rev.name = "Revert"
	rev.text = "Revert"
	rev.pressed.connect(_revert_display)
	for b in [keep, rev]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(190, 44)
		h.add_child(b)
	v.add_child(h)
	add_child(_confirm)

func _process(delta: float) -> void:
	tick(delta)
	if _refresh_label.is_visible_in_tree() and Time.get_ticks_msec() >= _next_refresh:
		_update_refresh()

## Advances the confirm countdown (also driven by tests).
func tick(delta: float) -> void:
	if not _confirm.visible:
		return
	_confirm_left -= delta
	var question := "Keep these display settings?"
	if _undo_pending:
		question = "Keep this display and undo all changes\nmade since opening Options?"
	_confirm_label.text = "%s\nReverting display in %d s" % [question, ceili(maxf(_confirm_left, 0.0))]
	if _confirm_left <= 0.0:
		_revert_display()

func _keep_display() -> void:
	_pending_old.clear()
	_confirm.visible = false
	_content.show()
	if _undo_pending:
		_restore_visit()
		return
	_rebuild("Video")
	_tabs.get_tab_bar().grab_focus()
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
		_status.text = "Undo canceled. Your edits are still active." if canceled_undo else "Display settings reverted."
