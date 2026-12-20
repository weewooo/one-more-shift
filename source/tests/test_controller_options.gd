extends RefCounted

const Settings := preload("res://game/core/game_settings.gd")

func run() -> Array:
	var failures := []
	var saved := Keybinds.serialize()
	Keybinds.reset_all()
	for invalid in ["axis:4:-1", "axis:5:-1", "axis:4:0", "axis:2:1", "joy:5", "joy:6"]:
		if Keybinds.bind(&"jump", 2, invalid, Keybinds.Mode.SWAP).ok:
			failures.append("unusable or reserved input accepted " + invalid)
	Keybinds.deserialize({"pad_fire": "axis:5:-1", "pad_ads": "axis:4:-1"})
	if Keybinds.get_pad_binding(&"fire") != "axis:5:1" or Keybinds.get_pad_binding(&"ads") != "axis:4:1":
		failures.append("invalid trigger save did not recover")
	# The -s unit runner begins before autoload registration. Exercise the
	# UI path only in a live tree, and always check the underlying swap.
	var tree := Engine.get_main_loop() as SceneTree
	var code := "axis:5:1"
	if tree != null and tree.root != null and tree.root.has_node("GameSettings"):
		_check_capture(failures)
	if not Keybinds.bind(&"jump", 2, code, Keybinds.Mode.SWAP).swapped:
		failures.append("trigger swap failed")

	var s := Settings.new()
	s.path = "user://controller_%d.cfg" % Time.get_ticks_usec()
	s.set_value(&"pad_move_deadzone", 0.29, false)
	s.set_value(&"pad_deadzone", 0.11, false)
	s.set_value(&"pad_sensitivity", 1.35, false)
	s.set_value(&"pad_ads_sensitivity", 0.65, false)
	s.set_value(&"pad_scope_sensitivity", 1.35, false)
	s.set_value(&"scope_sensitivity", 0.55, false)
	s.set_value(&"pad_vibration", 0.4, false)
	s.set_value(&"unbuffered_mouse", true, false)
	var fresh := Settings.new()
	fresh.path = s.path
	if s.save_settings() != OK or not fresh.load_settings():
		failures.append("controller settings round trip")
	for key in [&"pad_move_deadzone", &"pad_deadzone", &"pad_sensitivity", &"pad_ads_sensitivity", &"scope_sensitivity", &"pad_scope_sensitivity", &"pad_vibration"]:
		if not is_equal_approx(fresh.get_value(key), s.get_value(key)):
			failures.append("lost " + key)
	if Keybinds.get_pad_binding(&"jump") != code or Keybinds.get_pad_binding(&"fire") != "joy:0":
		failures.append("trigger swap lost after reload")
	fresh.set_value(&"pad_move_deadzone", 1.0, false)
	if fresh.get_value(&"pad_move_deadzone") != 0.5:
		failures.append("movement deadzone out of range")
	fresh.reset_category(&"camera", false)
	if fresh.get_value(&"unbuffered_mouse") or fresh.get_value(&"pad_vibration") != 0.0 or fresh.get_value(&"scope_sensitivity") != 1.0 or fresh.get_value(&"pad_scope_sensitivity") != 1.0:
		failures.append("scope or input defaults")
	if not is_equal_approx(fresh.get_value(&"pad_move_deadzone"), 0.2) or not is_equal_approx(fresh.get_value(&"pad_deadzone"), 0.14):
		failures.append("independent deadzone reset")
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(s.path + suffix))
	s.free()
	fresh.free()
	Keybinds.deserialize(saved)
	return failures

func _check_capture(failures: Array) -> void:
	var menu = load("res://game/ui/options_menu.gd").new()
	menu._status = Label.new()
	menu.add_child(menu._status)
	menu._listening = "jump:2"
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	for value in [0.42, 0.8, 1.0, 0.55, 0.98, 0.0]:
		trigger.axis_value = value
		if menu._capture_pad(trigger) != "":
			failures.append("held trigger confirmed a swap")
	trigger.axis_value = 0.8
	var code: String = menu._capture_pad(trigger)
	if code != "axis:5:1":
		failures.append("second press did not confirm")
	menu._stop_listening()
	menu._listening = "jump:2"
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	button.pressed = true
	if menu._capture_pad(button) != "" or menu._capture_pad(button) != "":
		failures.append("button without release confirmed a swap")
	menu._stop_listening()
	if Keybinds.get_pad_binding(&"reload") != "joy:2" or menu._pending_pad != "":
		failures.append("cancel modified reload or kept a pending swap")
	menu.free()
