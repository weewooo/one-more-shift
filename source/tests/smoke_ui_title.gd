extends Node
## Title screen smoke: builds with the blurred arena background, shows the version, Options opens. Headless friendly.

func _ready() -> void:
	var t := (load("res://game/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(t)
	for i in 30:
		await get_tree().process_frame
	var fails: Array = []
	if t.version_label == null or not t.version_label.text.begins_with("v"): fails.append("version label missing")
	if t.arena == null or t.camera == null: fails.append("3D background not built")
	elif t.arena.get_node_or_null("Player") != null or t.arena.get_node_or_null("UI") != null: fails.append("player/UI left in background")
	t.play_button.pressed.emit()
	await get_tree().process_frame
	if not t.picker.visible or t._menu.visible or t.version_label.visible or not t.picker.choices.push.has_focus():
		fails.append("Play must open the picker and focus Push")
	for id in ["push", "daily", "survival", "training", "route", "private"]:
		if not t.picker.choices.has(id):
			fails.append("Missing mode " + id)
	if t.picker.choices.has("arena") != ArenaUnlock.is_arena_unlocked():
		fails.append("Arena availability disagrees with saved progress")
	for id in t.picker.choices:
		var button: Button = t.picker.choices[id]
		button.grab_focus()
		if button.disabled or t.picker.selected != id:
			fails.append("Unavailable or unfocusable mode " + id)
	if t.picker.choices.has("route"):
		t.picker.choices.route.grab_focus()
		t.picker.choices.route.pressed.emit()
		await get_tree().process_frame
		var editor = t._root.get_child(-1)
		if t.picker.visible or not editor.has_signal("play_requested"):
			fails.append("Route editor did not open")
		else:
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
	t.open_options()
	if not t.options.visible: fails.append("options did not open")
	if fails.is_empty():
		print("TITLE SMOKE PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("TITLE SMOKE FAIL: ", m)
		get_node("/root/AudioDirector").quit_game(1)
