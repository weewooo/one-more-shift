extends Node
## Title screen smoke: builds with the blurred arena background, shows the version, Options opens. Headless friendly.

const Check := preload("res://game/ui/update_check.gd")

func _ready() -> void:
	_run.call_deferred()

func _pad(key: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = key
		e.pressed = down
		get_viewport().push_input(e, true)
		await get_tree().process_frame
	await get_tree().process_frame

## Optional integration captures via the private desktop with isolated APPDATA.
func _capture(tag: String, failures: Array, settle := true) -> void:
	if DisplayApplier.headless() or not OS.get_cmdline_user_args().has("--capture-access"):
		return
	if settle:
		await get_tree().create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "user://access_%s_%dx%d.png" % [tag, image.get_width(), image.get_height()]
	if image.save_png(path) != OK:
		failures.append("Could not save " + path)
	else:
		print("ACCESS CAPTURE ", ProjectSettings.globalize_path(path))

# Fixture draws through production UI components without awarding progress or
# starting a run. Actual combat coverage stays in the integrated gameplay pass.
func _hud_fixture(t: TitleScreen, failures: Array) -> void:
	if DisplayApplier.headless() or not OS.get_cmdline_user_args().has("--capture-access"):
		return
	var initial := {}
	for key in [&"resolution", &"hud_scale", &"flash_reduction", &"hitmarker"]:
		initial[key] = GameSettings.get_value(key)
	GameSettings.set_value(&"resolution", Vector2i(1280, 720), false)
	GameSettings.set_value(&"flash_reduction", true, false)
	GameSettings.set_value(&"hitmarker", true, false)
	t._menu.hide()
	var hud := Hud.new()
	var feed := SkillshotFeed.new()
	t.add_child(hud)
	t.add_child(feed)
	hud._on_weapon(load("res://game/data/weapons/pistol.tres"))
	hud._on_ammo(1, 24)
	hud._on_health(25, 100)
	for scale_value in [0.7, 1.6]:
		GameSettings.set_value(&"hud_scale", scale_value, false)
		await get_tree().create_timer(0.55).timeout
		feed.entries.clear()
		feed.push({"name": "Dome Shot", "id": "dome_shot", "points": 100})
		hud._on_hit(null, {"player_shot": true, "lethal": true})
		await _capture("hud_fixture_%.1f" % scale_value, failures, false)
		if hud._punch > 0.0 or not hud._hp_events.is_empty():
			failures.append("Reduced flashes should suppress ammo punch and damage trace")
	hud.queue_free()
	feed.queue_free()
	for key in initial:
		GameSettings.set_value(key, initial[key], false)
	t._menu.show()

func _run() -> void:
	var fails: Array = []
	# Exercise the real session signal without requesting or opening a URL.
	var lookup := Check.create_session()
	get_tree().root.add_child(lookup)
	var before := Check.new()
	before.installed = "0.3.4"
	add_child(before)
	await get_tree().process_frame
	if before.visible or before._session != lookup:
		fails.append("Update check must start hidden and reuse the session")
	before.free()
	var release := {"tag_name": "v0.3.5", "draft": false, "prerelease": true,
		"assets": [{"name": Check.INSTALLER, "state": "uploaded"}]}
	lookup.request_completed.emit(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), JSON.stringify([release]).to_utf8_buffer())
	for installed in ["0.3.4", "0.3.5", "0.4.0", "invalid"]:
		var after := Check.new()
		after.installed = installed
		add_child(after)
		await get_tree().process_frame
		if after.visible != (installed == "0.3.4") or after._session != lookup:
			fails.append("Unexpected update display on return for " + installed)
		after.free()
	var initial_resolution: Vector2i = GameSettings.get_value(&"resolution")
	var first := not FileAccess.file_exists(TitleScreen.SEEN_NOTES)
	var t := (load("res://game/ui/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
	add_child(t)
	for i in 30:
		await get_tree().process_frame
	if t.version_label == null or not t.version_label.text.begins_with("v"): fails.append("version label missing")
	if t.arena == null or t.camera == null: fails.append("3D background not built")
	elif t.arena.get_node_or_null("Player") != null or t.arena.get_node_or_null("UI") != null: fails.append("player/UI left in background")
	if first and not t.notes.visible:
		fails.append("Missing first-launch patch notes")
	if TitleScreen.revision("Private development build 79d65d6") != "79d65d6" or not TitleScreen.revision("unknown").is_empty():
		fails.append("Revision extraction failed")
	if not t.notes.visible:
		t.notes_button.pressed.emit()
	await _capture("patch_notes", fails)
	var sheet := t.notes.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, t.notes.size)
	var play := t.play_button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, t.play_button.size)
	if sheet.intersects(play) or not get_viewport().get_visible_rect().encloses(sheet):
		fails.append("Patch notes overlap Play or extend beyond viewport")
	await _pad(JOY_BUTTON_B)
	if t.notes.visible or not t.play_button.has_focus():
		fails.append("Pad Back did not dismiss patch notes")
	var update := t.find_child("UpdateCheck", true, false) as Check
	t.play_button.pressed.emit()
	if update.visible:
		fails.append("Update should be hidden outside title")
	await get_tree().process_frame
	if not t.picker.visible or t._menu.visible or t.version_label.visible or not t.picker.choices.push.has_focus():
		fails.append("Play must open the picker and focus Push")
	for id in ["push", "daily", "survival", "training", "route"]:
		if not t.picker.choices.has(id):
			fails.append("Missing mode " + id)
	if t.picker.choices.survival.text != "ZOMBIE":
		fails.append("Expected Zombie mode label")
	if t.picker.choices.has("arena") != ArenaUnlock.is_arena_unlocked():
		fails.append("Arena availability disagrees with saved progress")
	var hint := t.picker.find_child("ArenaHint", true, false) as Label
	if not ArenaUnlock.is_arena_unlocked() and (hint == null or not hint.is_visible_in_tree()):
		fails.append("Missing Arena unlock instructions")
	if ArenaUnlock.is_arena_unlocked() and hint != null and hint.is_visible_in_tree():
		fails.append("Arena is open, but the list still says how to unlock it")
	for id in t.picker.choices:
		var button: Button = t.picker.choices[id]
		button.grab_focus()
		if button.disabled or t.picker.selected != id:
			fails.append("Unavailable or unfocusable mode " + id)
	if t.picker.choices.has("route"):
		if not DisplayApplier.headless() and OS.get_cmdline_user_args().has("--capture-access"):
			GameSettings.set_value(&"resolution", Vector2i(2520, 1080), false)
			await get_tree().create_timer(0.3).timeout
		t.picker.choices.route.grab_focus()
		await _capture("mode_picker", fails)
		t.picker.rows[&"alone"].pressed.emit()
		await get_tree().process_frame
		var editor = t._root.get_child(-1)
		if t.picker.visible or not editor.has_signal("play_requested"):
			fails.append("Route editor did not open")
		else:
			await _capture("editor", fails)
			editor._back()
			await get_tree().process_frame
			if not t.picker.choices.route.has_focus():
				fails.append("Route editor did not restore focus")
	var back := InputEventAction.new()
	back.action = "ui_cancel"
	back.pressed = true
	t.picker._unhandled_input(back)
	await get_tree().process_frame
	if not t._menu.visible or not t.play_button.has_focus() or t.picker.visible:
		fails.append("Back did not restore Play")
	if update.visible != Check.newer(lookup.version, t.version()):
		fails.append("Update visibility did not follow title visibility")
	if not DisplayApplier.headless() and OS.get_cmdline_user_args().has("--capture-access"):
		GameSettings.set_value(&"resolution", initial_resolution, false)
	t.open_options()
	if not t.options.visible: fails.append("options did not open")
	var previous_path: String = GameSettings.path
	GameSettings.path = "user://missing_%d/settings.cfg" % OS.get_process_id()
	t.options.request_close()
	await get_tree().process_frame
	if not t.options._save_warning.visible or not t.options._retry.has_focus():
		fails.append("Failed save did not offer a focused retry")
	await _capture("save_error", fails)
	GameSettings.path = "user://options_retry_%d.cfg" % OS.get_process_id()
	await _pad(JOY_BUTTON_A)
	if t.options.visible or not FileAccess.file_exists(GameSettings.path):
		fails.append("Controller retry did not save and close")
	GameSettings.path = previous_path
	await _hud_fixture(t, fails)
	if fails.is_empty():
		print("TITLE SMOKE PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("TITLE SMOKE FAIL: ", m)
		get_node("/root/AudioDirector").quit_game(1)
