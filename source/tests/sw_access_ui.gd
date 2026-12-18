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

func _check_sockets(view: Variant, id: StringName) -> void:
	var bounds := Rect2(Vector2.ZERO, view.size)
	var previous := -1.0
	for slot in [&"muzzle", &"fore", &"grip"]:
		var point: Vector2 = view.hotspot(slot)
		_check(bounds.has_point(point) and point.x > previous, "Bad %s socket on %s at %s in %s" % [slot, id, point, bounds])
		previous = point.x

func _check_models(bench: Variant) -> void:
	var count := ViewMaterials.live_count()
	var view: Variant = bench.preview
	for id in Loadout.available():
		bench.pick_weapon(id)
		view.show_weapon(id, [])
		await get_tree().process_frame
		_check_sockets(view, id)
		var model := view._model as Node3D
		var muzzle := model.find_child("Muzzle", true, false) as Node3D
		var stock := muzzle.position if muzzle != null else Vector3.ZERO
		var parts := ["extension", "rail"] if id == &"ar" else ["brake", "wrap"]
		view.show_weapon(id, parts)
		await get_tree().process_frame
		_check_sockets(view, id)
		var group := model.get_node_or_null("Attachments")
		_check(group != null and group.has_node(parts[0]) and group.has_node(parts[1]), "Missing fittings for %s" % id)
		if muzzle != null:
			_check(muzzle.position.z < stock.z, "Muzzle did not extend on %s" % id)
		view.show_weapon(id, [])
		_check(model.get_node_or_null("Attachments") == null, "Attachments survived removal on %s" % id)
		if muzzle != null:
			_check(muzzle.position.is_equal_approx(stock), "Muzzle did not return on %s" % id)
	_check(ViewMaterials.live_count() == count, "Preview registered live gameplay materials")

func _bench_controls(title: TitleScreen, panel: LoadoutPanel, id: StringName) -> void:
	# The isolated profile must not already contain player progress.
	if FileAccess.file_exists(BenchProgress.PATH):
		failures.append("Workbench tests need an isolated empty profile")
		return
	var initial := panel.picks.duplicate()
	var sight := Loadout.optic_of(id)
	for mode in ["push", "daily", "arena", "training"]:
		if mode == "daily":
			DailySeed.begin(get_tree())
		elif mode == "arena":
			ArenaRun.begin(get_tree(), 73)
		elif mode == "training":
			title._set_training(true)
		var origin := panel.cards[id] as Button
		origin.grab_focus()
		if mode == "push":
			await _pad(JOY_BUTTON_X)
		elif mode == "daily":
			await _key(KEY_T)
		else:
			origin = panel.bench_button
			origin.grab_focus()
			await _pad(JOY_BUTTON_A)
		var bench: Variant = panel.bench
		_check(is_instance_valid(bench), "Workbench did not open in %s" % mode)
		if is_instance_valid(bench):
			_check(bench.weapon_id == id and not panel.visible and not title._menu.visible, "Wrong bench or menu overlap in %s" % mode)
			_check(get_viewport().gui_get_focus_owner() != null and bench.is_ancestor_of(get_viewport().gui_get_focus_owner()), "Workbench has no focus in %s" % mode)
			if mode == "push":
				bench.preview_attachment(&"brake")
				_check(not bench.apply_selection() and BenchProgress.equipped(id).is_empty(), "Locked preview was saved")
				await _pad(JOY_BUTTON_RIGHT_SHOULDER)
				_check(bench.weapon_id != id, "Shoulder did not change weapon")
				await _pad(JOY_BUTTON_LEFT_SHOULDER)
				_check(bench.weapon_id == id, "Shoulder did not return to first weapon")
				await _check_models(bench)
				var cfg := ConfigFile.new()
				for part in BenchProgress.TASKS:
					cfg.set_value("counts", part, BenchProgress.TASKS[part][0])
				_check(BenchProgress._write(cfg), "Could not set up isolated unlock fixture")
				bench.pick_weapon(id)
				bench.preview_attachment(&"brake")
				_check(bench.apply_selection(), "Could not install unlocked brake")
				bench.preview_attachment(&"wrap")
				_check(bench.apply_selection(), "Could not equip second part")
				bench.preview_attachment(&"rail")
				_check(not bench.apply_selection(), "Third part was accepted")
			elif mode == "daily":
				_check(bench.fitted.size() == 2, "Fitted parts not persisted")
				for part in [&"brake", &"wrap"]:
					bench.preview_attachment(part)
					_check(bench.apply_selection(), "Could not remove %s" % part)
			if mode in ["daily", "training"]:
				await _key(KEY_ESCAPE)
			else:
				await _pad(JOY_BUTTON_B)
			_check(panel.bench == null and panel.visible and not title._menu.visible and origin.has_focus(), "Workbench return lost menu focus in %s" % mode)
			_check(panel.picks == initial and Loadout.optic_of(id) == sight, "Workbench changed staged weapons or optics")
			_check((panel._preview._model.get_node_or_null("Attachments") != null) == (mode == "push"), "Loadout did not refresh fittings in %s" % mode)
		_check((not DailySeed.active(get_tree()).is_empty()) == (mode == "daily"), "Daily flag leaked in %s" % mode)
		_check(ArenaRun.active(get_tree()) == (mode == "arena"), "Arena flag leaked in %s" % mode)
		_check(get_tree().has_meta(&"training_mode") == (mode == "training"), "Training flag leaked in %s" % mode)
		DailySeed.clear(get_tree())
		ArenaRun.end(get_tree())
		title._set_training(false)
	if FileAccess.file_exists(BenchProgress.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BenchProgress.PATH))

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
	await _pad(JOY_BUTTON_A)
	var panel := title.loadout_panel
	_check(panel.visible and not title._menu.visible and not title.options.visible, "Pad A did not open Loadout cleanly")
	if panel.visible:
		var id := panel.picks[0]
		_check(panel.cards[id].has_focus(), "Loadout did not focus the first equipped weapon")
		var optic := Loadout.optic_of(id)
		await _pad(JOY_BUTTON_DPAD_RIGHT)
		_check(Loadout.optics_for(id).size() == 1 or Loadout.optic_of(id) != optic, "D-pad did not cycle optics")
		await _bench_controls(title, panel, id)
		await _pad(JOY_BUTTON_B)
		_check(not panel.visible and title._menu.visible and loadout.has_focus(), "B did not return focus to Loadout")
		_check(Loadout.optic_of(id) == optic, "B failed to discard staged changes")
	title.queue_free()
	await get_tree().process_frame

func _controller_options(options: OptionsMenu) -> void:
	options._tabs.current_tab = 1
	await get_tree().process_frame
	var page := options._pages.Camera.box as VBoxContainer
	var curve := page.find_child("PadResponse", true, false) as OptionButton
	var speed := page.find_child("PadSpeed", true, false) as HSlider
	var ads := page.find_child("PadADS", true, false) as HSlider
	var deadzone := page.find_child("PadDeadzone", true, false) as HSlider
	var help := page.find_child("PadResponseHelp", true, false) as Label
	if curve == null or speed == null or ads == null or deadzone == null or help == null:
		failures.append("Controller options are incomplete")
		return
	var bindings := Keybinds.serialize()
	var mouse_ads := float(GameSettings.get_value(&"ads_sensitivity"))
	curve.grab_focus()
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(speed.has_focus(), "D-pad did not reach controller speed")
	await _pad(JOY_BUTTON_DPAD_UP)
	_check(curve.has_focus(), "D-pad did not return to response preset")
	curve.select(1)
	curve.item_selected.emit(1)
	_check(curve.has_focus() and GameSettings.get_value(&"pad_curve_mode") == 1, "Selecting Linear lost focus or did not apply")
	_check(help.text.contains("Direct"), "Linear explanation missing")
	ads.value = 0.52
	deadzone.value = 0.08
	curve.select(0)
	curve.item_selected.emit(0)
	_check(is_equal_approx(float(GameSettings.get_value(&"pad_ads_sensitivity")), 0.52), "Standard lost ADS adjustment")
	_check(is_equal_approx(float(GameSettings.get_value(&"ads_sensitivity")), mouse_ads), "Stick menu changed mouse ADS")
	var reset := page.get_child(-1) as Button
	reset.grab_focus()
	reset.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(options._tabs.get_tab_bar().has_focus(), "Controller page reset lost tab focus")
	_check(GameSettings.get_value(&"pad_curve_mode") == 0 and is_equal_approx(float(GameSettings.get_value(&"pad_deadzone")), 0.14), "Controller reset incomplete")
	_check(Keybinds.serialize() == bindings, "Camera reset modified key bindings")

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
	var hook := options._bind_buttons["grapple:2"] as Button
	hook.grab_focus()
	await _pad(JOY_BUTTON_A)
	_check(options._listening == "grapple:2", "A did not start pad remapping")
	await _pad(JOY_BUTTON_START)
	_check(options.visible and options._listening == "", "Start should cancel remapping and stay in options")
	await _controller_options(options)
	options._tabs.current_tab = 4
	GameSettings.set_value(&"gfx_bloom", not GameSettings.get_value(&"gfx_bloom"), false)
	var preset := options._tabs.find_child("GraphicsPreset", true, false) as OptionButton
	_check(preset.get_selected_id() == GameSettings.CUSTOM_PRESET, "Manual graphics edit did not show Custom")
	options._tabs.current_tab = 3
	var bar := options._tabs.get_tab_bar()
	GameSettings.set_value(&"window_mode", 0, false)
	GameSettings.set_value(&"resolution", Vector2i(1280, 720), false)
	GameSettings.set_value(&"fps_cap", 120)
	var reset := options._pages.Video.box.get_child(-1) as Button
	reset.pressed.emit()
	_check(options._confirm.visible and not bar.is_visible_in_tree(), "Video reset missing modal confirmation")
	var disk := ConfigFile.new()
	_check(disk.load(GameSettings.path) == OK and disk.get_value("settings", "window_mode") == 0, "Display trial was saved before confirmation")
	options.tick(OptionsMenu.REVERT_SECONDS + 0.1)
	_check(bar.has_focus(), "Video tab lost focus on timeout")
	_check(GameSettings.get_value(&"window_mode") == 0 and GameSettings.get_value(&"resolution") == Vector2i(1280, 720) and GameSettings.get_value(&"fps_cap") == 120, "Timeout did not restore the full video page")
	reset = options._pages.Video.box.get_child(-1) as Button
	reset.pressed.emit()
	options._keep_display()
	_check(bar.has_focus(), "Video tab lost focus on Keep")
	options._risky(&"resolution", Vector2i(1280, 720))
	options.request_close()
	_check(options.visible and bar.has_focus(), "Esc should revert the trial and stay in Video")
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
