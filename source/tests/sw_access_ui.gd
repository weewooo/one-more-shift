extends Node
## R41/R44. Headless checks with a temporary APPDATA. Never change a real display.
var failures: Array[String] = []

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	await get_tree().process_frame

const BenchProgress := preload("res://game/progress/attachment_progress.gd")

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	await get_tree().process_frame

func _tile(panel: LoadoutPanel, id: StringName) -> void:
	panel.tiles[panel._options.find(id)].grab_focus()
	await _pad(JOY_BUTTON_A)

## Opens the gun list first, like the word CHANGE does.
func _gun(panel: LoadoutPanel, id: StringName) -> void:
	if panel.place != &"gun":
		panel.change[panel.hold].grab_focus()
		await _pad(JOY_BUTTON_A)
	await _tile(panel, id)

func _place(panel: LoadoutPanel, at: StringName) -> void:
	(panel.pins[at] as Button).grab_focus()
	await _pad(JOY_BUTTON_A)
	_check(panel.place == at and get_viewport().gui_get_focus_owner() in panel.tiles, "A on %s did not lead to its choices" % at)

## Everything with the controller only: gun, sight, skin, parts, profile, back.
func _loadout_controls(panel: LoadoutPanel) -> void:
	if FileAccess.file_exists(BenchProgress.PATH):
		failures.append("Loadout tests need an isolated empty profile")
		return
	_check(panel._names.size() == Loadout.PLACES and panel.holds[0].has_focus(), "Loadout did not open on the first gun with five profiles")
	await _gun(panel, &"ar")
	_check(Loadout.slots() == [&"ar", &"pump"], "A did not take the rifle")
	await _gun(panel, &"pump")
	_check(Loadout.slots() == [&"pump", &"ar"], "the gun in the other hand did not trade places")
	panel.show_hold(1)
	await _place(panel, &"sight")
	await _tile(panel, &"holo")
	_check(Loadout.optic_of(&"ar") == &"holo", "sight not mounted")
	await _pad(JOY_BUTTON_B)
	_check(panel.visible and panel.place == LoadoutPanel.HOME and panel.pins[&"sight"].has_focus(), "B did not close the sights only")
	await _tile(panel, &"crane_yellow")
	_check(Loadout.skin_of(&"ar") != null, "skin not worn")
	await _place(panel, &"muzzle")
	await _tile(panel, &"brake")
	_check(BenchProgress.equipped(&"ar").is_empty() and panel._message.contains("Locked"), "locked part was fitted or gave no reason")
	var cfg := ConfigFile.new()
	for part in BenchProgress.TASKS:
		cfg.set_value("counts", part, BenchProgress.TASKS[part][0])
	_check(BenchProgress._write(cfg), "Could not set up isolated unlock fixture")
	panel.refresh()
	await _tile(panel, &"brake")
	await _place(panel, &"grip")
	await _tile(panel, &"wrap")
	await _place(panel, &"fore")
	await _tile(panel, &"rail")
	panel.go_home()
	_check(BenchProgress.equipped(&"ar") == ["brake", "wrap"], "two parts expected, got %s" % [BenchProgress.equipped(&"ar")])
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check(Loadout.active_profile() == panel._names[1] and Loadout.slots() == [Loadout.STARTERS[0][1], Loadout.STARTERS[0][2]], "RB did not load the next profile")
	await _gun(panel, &"splitter")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	_check(Loadout.slots() == [&"pump", &"ar"] and Loadout.optic_of(&"ar") == &"holo" and BenchProgress.equipped(&"ar") == ["brake", "wrap"], "LB did not bring the first profile back")
	Loadout.reset()          # as after a restart
	_check(Loadout.slots() == [&"pump", &"ar"] and Loadout.optic_of(&"ar") == &"holo" and Loadout.skin_of(&"ar").id == &"crane_yellow", "changes were not saved by themselves")
	_check(Loadout.select_profile(panel._names[1]) and Loadout.slots().has(&"splitter"), "change in the second profile was not saved")
	Loadout.select_profile(panel._names[0])
	panel.refresh()
	var account := preload("res://tests/unlock_stub.gd").new()
	panel.unlocks = account
	panel.show_hold(0)
	await _gun(panel, &"midge")
	panel.unlock_button.grab_focus()
	await _pad(JOY_BUTTON_A)
	_check(not account.owned("weapon/midge"), "a tap on A bought a gun")
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = down
		get_viewport().push_input(event, true)
		if down:
			await get_tree().create_timer(LoadoutPanel.HOLD_SECONDS + 0.3).timeout
	await get_tree().process_frame
	_check(account.owned("weapon/midge") and account.points == 4400, "holding A did not unlock once")
	_check(Loadout.slots() == [&"pump", &"ar"] and panel.look == &"midge", "unlocking changed the loadout by itself")
	await _pad(JOY_BUTTON_A)
	_check(Loadout.slots() == [&"midge", &"ar"], "the unlocked gun was not taken with the same button")
	_check(panel.place == LoadoutPanel.HOME, "the gun list stayed open after choosing")
	await _gun(panel, &"pump")
	panel.unlocks = LoadoutPanel.Unlocks.new()
	panel.refresh()
	panel.rename_button.grab_focus()
	await _pad(JOY_BUTTON_A)
	_check(panel.name_edit.visible and panel.name_edit.has_focus(), "rename did not open")
	panel.name_edit.text = "Yard"
	await _key(KEY_ENTER)
	_check(Loadout.active_profile() == "Yard" and Loadout.profile_names()[0] == "Yard" and not panel.name_edit.visible, "profile was not renamed")
	panel.start_rename()
	panel.name_edit.text = "Nope"
	await _key(KEY_ESCAPE)
	_check(panel.visible and Loadout.active_profile() == "Yard", "Esc while renaming left the screen or kept the name")

func _title_controls() -> void:
	var title := TitleScreen.new()
	title.background = false
	add_child(title)
	await get_tree().process_frame
	var loadout: Button
	for button in title._menu.find_children("*", "Button", true, false):
		if button.text == "LOADOUT":
			loadout = button
	if loadout == null:
		failures.append("Loadout missing from title")
		title.queue_free()
		return
	loadout.grab_focus()
	var panel := title.loadout_panel
	_check(panel.unlocks is UnlockShop and panel.unlocks.active(), "the title opens the loadout without the account")
	panel.unlocks = LoadoutPanel.Unlocks.new()
	await _pad(JOY_BUTTON_A)
	_check(panel.visible and not title._menu.visible and not title.options.visible, "Pad A did not open Loadout cleanly")
	if panel.visible:
		await _loadout_controls(panel)
		await _pad(JOY_BUTTON_B)
		_check(not panel.visible and title._menu.visible and loadout.has_focus(), "B did not return focus to Loadout")
	for file in [BenchProgress.PATH, Loadout.PATH]:
		for suffix in ["", ".bak"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file + suffix))
	Loadout.reset()
	title.queue_free()
	await get_tree().process_frame

func _controller_options(options: OptionsMenu) -> void:
	options.show_group("Controls")
	options._more_box.show()
	await get_tree().process_frame
	var curve: Control = options.rows[&"pad_curve_mode"].control
	var ads: HSlider = options.rows[&"pad_ads_sensitivity"].control
	var deadzone: HSlider = options.rows[&"pad_deadzone"].control
	var bindings := Keybinds.serialize()
	var mouse_ads := float(GameSettings.get_value(&"ads_sensitivity"))
	curve.grab_focus()
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(options.rows[&"pad_scope_sensitivity"].control.has_focus(), "D-pad did not reach the next row")
	await _pad(JOY_BUTTON_DPAD_UP)
	_check(curve.has_focus(), "D-pad did not return to the stick response")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check(curve.has_focus() and GameSettings.get_value(&"pad_curve_mode") == 1, "Selecting Linear lost focus or did not apply")
	ads.value = 0.52
	deadzone.value = 0.08
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(is_equal_approx(float(GameSettings.get_value(&"pad_ads_sensitivity")), 0.52), "Standard lost ADS adjustment")
	_check(is_equal_approx(float(GameSettings.get_value(&"ads_sensitivity")), mouse_ads), "Stick menu changed mouse ADS")
	options._reset.grab_focus()
	await _pad(JOY_BUTTON_A)
	_check(options._reset.has_focus(), "Reset lost the focus")
	_check(GameSettings.get_value(&"pad_curve_mode") == 0 and is_equal_approx(float(GameSettings.get_value(&"pad_deadzone")), 0.14), "Controller reset incomplete")
	_check(Keybinds.serialize() == bindings, "Controls reset modified key bindings")

func _ready() -> void:
	if not DisplayApplier.headless():
		printerr("sw_access_ui requires --headless")
		get_tree().quit(2)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var old_path := GameSettings.path
	GameSettings.path = "user://sw_access_ui_%d.cfg" % OS.get_process_id()
	await _title_controls()
	_check(KillFeed.method_name({"tags":["environment:press", "roller"]}) == "Roller", "Roller shown as press")
	_check(KillFeed.method_name({"tags":["environment:press"]}) == "Press", "Press label changed")
	var ui := UiRoot.new()
	add_child(ui)
	var push := PushRun.new()
	push.name = "Push"
	add_child(push)
	await get_tree().process_frame
	await _pad(JOY_BUTTON_START)
	_check(ui.pause_panel.visible and ui._first_btn.has_focus(), "Start did not open pause with Resume focused")
	_check(not ui.hud.visible and not (ui.feedback.get("_effects") as CanvasLayer).visible and not push.meter.visible, "Gameplay HUD overlaps pause")
	_check(Keybinds.prompt(&"kick") == "RB" and Keybinds.prompt(&"grenade") == "D-Up", "Wrong controller prompts")
	var locked := not ArenaUnlock.is_arena_unlocked()
	var arena: Button
	for button in ui.pause_panel.find_children("*", "Button", true, false):
		if button.text.begins_with("ARENA"):
			arena = button
	_check(arena != null and arena.disabled == locked, "Pause bypasses Arena unlock")
	if locked:
		ui._switch_room()
		_check(not ArenaRun.active(get_tree()) and ui.pause_panel.visible, "Locked Arena shortcut started a run")
	ui._open_options()
	var options := ui.options
	options.show_group("Keys")
	var hook := options._bind_buttons["grapple:2"] as Button
	hook.grab_focus()
	await _pad(JOY_BUTTON_A)
	_check(options._listening == "grapple:2", "A did not start pad remapping")
	await _pad(JOY_BUTTON_START)
	_check(options.visible and options._listening == "", "Start should cancel remapping and stay in options")
	await _controller_options(options)
	options.show_group("Picture")
	GameSettings.set_value(&"gfx_bloom", not GameSettings.get_value(&"gfx_bloom"), false)
	_check(OptionsMenu.QUALITY[options.rows[&"gfx_preset"].control.selected] == GameSettings.CUSTOM_PRESET, "Manual graphics edit did not show Custom")
	var bar: Button = options._tabs.Picture
	GameSettings.set_value(&"window_mode", 0, false)
	GameSettings.set_value(&"resolution", Vector2i(1280, 720), false)
	GameSettings.set_value(&"fps_cap", 120)
	options._reset.pressed.emit()
	_check(options._confirm.visible and not bar.is_visible_in_tree(), "Picture reset missing modal confirmation")
	var disk := ConfigFile.new()
	_check(disk.load(GameSettings.path) == OK and disk.get_value("settings", "window_mode") == 0, "Display trial was saved before confirmation")
	options.tick(OptionsMenu.REVERT_SECONDS + 0.1)
	_check(bar.has_focus(), "Picture group lost focus on timeout")
	_check(GameSettings.get_value(&"window_mode") == 0 and GameSettings.get_value(&"resolution") == Vector2i(1280, 720) and GameSettings.get_value(&"fps_cap") == 120, "Timeout did not restore the whole group")
	options._reset.pressed.emit()
	options._keep_display()
	_check(bar.has_focus(), "Picture group lost focus on Keep")
	options._risky(&"resolution", Vector2i(1280, 720))
	options.request_close()
	_check(options.visible and bar.has_focus(), "Esc should revert the trial and stay in Picture")
	_check(disk.load(GameSettings.path) == OK and disk.get_value("settings", "resolution") == Vector2i.ZERO, "Native resolution sentinel lost after revert")
	options.request_close()
	_check(ui.pause_panel.visible and ui._first_btn.has_focus(), "Options did not restore pause focus")
	await _pad(JOY_BUTTON_B)
	_check(not get_tree().paused and ui.hud.visible and (ui.feedback.get("_effects") as CanvasLayer).visible and push.meter.visible, "Gameplay HUD missing after Resume")
	Input.action_press(&"move_forward")
	ToggleState.auto_sprint = true
	ToggleState.enabled[&"ads"] = true
	ToggleState.latched[&"ads"] = true
	_check(not ToggleState.active(&"sprint"), "Auto-sprint ignored toggled ADS")
	ToggleState.latched.clear()
	_check(ToggleState.active(&"sprint"), "Auto-sprint did not resume")
	Input.action_release(&"move_forward")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	GameSettings.path = old_path
	for failure in failures:
		printerr("SW-UI FAIL ", failure)
	print("SW-UI PASSED" if failures.is_empty() else "SW-UI FAILED")
	get_node("/root/AudioDirector").quit_game(int(not failures.is_empty()))
