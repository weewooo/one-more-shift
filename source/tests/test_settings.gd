extends RefCounted
## Headless logic: settings save/load roundtrip, keybind conflicts, unbound prevention, reset.

const SettingsScript := preload("res://game/core/game_settings.gd")

func run() -> Array:
	var f: Array = []
	var saved := Keybinds.serialize()
	var path := "user://test_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Keybinds.reset_all()

	# --- settings roundtrip ---
	var s = SettingsScript.new()
	s.path = path
	s.set_value(&"sensitivity", 2.5, false)
	s.set_value(&"fov", 100.0, false)
	s.set_value(&"invert_y", true, false)
	s.set_value(&"crosshair_color", Color(1, 0, 0, 1), false)
	s.set_value(&"window_mode", 1, false)
	s.set_value(&"resolution", Vector2i(1920, 1080), false)
	s.set_value(&"fps_cap", 360, false)
	s.set_value(&"fps_cap", 77, false)   # invalid cap is rejected -> default 0
	s.set_value(&"fps_cap", 360, false)
	s.set_value(&"vol_music", 5.0, false) # clamped to 1.0
	if s.save_settings() != OK:
		f.append("save failed")
	var s2 = SettingsScript.new()
	s2.path = path
	if not s2.load_settings():
		f.append("load failed")
	if not is_equal_approx(s2.get_value(&"sensitivity"), 2.5): f.append("sensitivity not persisted")
	if s2.get_value(&"invert_y") != true: f.append("invert_y not persisted")
	if s2.get_value(&"crosshair_color") != Color(1, 0, 0, 1): f.append("crosshair_color not persisted")
	if s2.get_value(&"window_mode") != 1: f.append("window_mode not persisted")
	if s2.get_value(&"resolution") != Vector2i(1920, 1080): f.append("resolution not persisted")
	if s2.get_value(&"fps_cap") != 360: f.append("fps_cap 360 not persisted")
	if not is_equal_approx(s2.get_value(&"vol_music"), 1.0): f.append("volume not clamped")
	s.set_value(&"fps_cap", 77, false)
	if s.get_value(&"fps_cap") != 0: f.append("invalid fps cap accepted")
	s2.reset_to_defaults()
	if not is_equal_approx(s2.get_value(&"sensitivity"), 0.7) or s2.get_value(&"window_mode") != 1:
		f.append("reset did not restore defaults")
	var s3 = SettingsScript.new()
	s3.path = path
	s3.load_settings()
	if not is_equal_approx(s3.get_value(&"fov"), 90.0): f.append("reset not persisted")
	s.free(); s2.free(); s3.free()

	# --- keybinds ---
	Keybinds.reset_all()
	var fire_def := Keybinds.get_bindings(&"fire")
	if fire_def != ["mouse:1"]: f.append("fire default wrong: %s" % [fire_def])
	# conflict detection
	if Keybinds.find_conflict(&"jump", "key:%d" % KEY_W) != &"move_forward": f.append("conflict not detected")
	if Keybinds.find_conflict(&"move_forward", "key:%d" % KEY_W) != &"": f.append("self conflict reported")
	# reject mode
	var r := Keybinds.bind(&"jump", 0, "key:%d" % KEY_W, Keybinds.Mode.REJECT)
	if r["ok"] or Keybinds.get_bindings(&"jump") != ["key:%d" % KEY_SPACE]: f.append("reject mode changed bindings")
	# swap mode
	r = Keybinds.bind(&"jump", 0, "key:%d" % KEY_W, Keybinds.Mode.SWAP)
	if not r["ok"] or not r["swapped"]: f.append("swap failed")
	if Keybinds.get_bindings(&"jump") != ["key:%d" % KEY_W]: f.append("jump not W after swap")
	if Keybinds.get_bindings(&"move_forward") != ["key:%d" % KEY_SPACE]: f.append("forward not Space after swap")
	# mouse wheel binding
	r = Keybinds.bind(&"weapon_1", 1, "mouse:%d" % MOUSE_BUTTON_WHEEL_LEFT)   # wheel up/down are weapon_prev/next by default
	if not r["ok"]: f.append("wheel bind failed")
	# reserved key
	if Keybinds.bind(&"reload", 0, "key:%d" % KEY_ESCAPE)["ok"]: f.append("Esc was bindable")
	# swap impossible when target slot empty -> rejected, nobody unbound
	r = Keybinds.bind(&"move_back", 1, "key:%d" % KEY_W, Keybinds.Mode.SWAP)
	if r["ok"]: f.append("swap into empty slot should be rejected")
	# --- unbound prevention ---
	for a in Keybinds.ACTIONS:
		while Keybinds.unbind(a, 0):
			pass
		if Keybinds.get_bindings(a).is_empty():
			f.append("%s ended unbound" % a)
	if Keybinds.unbind(&"fire", 0): f.append("last binding removable")
	# --- persistence of binds ---
	Keybinds.reset_all()
	Keybinds.bind(&"reload", 0, "key:%d" % KEY_T)
	var snap := Keybinds.serialize()
	Keybinds.reset_all()
	if Keybinds.get_bindings(&"reload") != ["key:%d" % KEY_R]: f.append("reset_all failed")
	Keybinds.deserialize(snap)
	if Keybinds.get_bindings(&"reload") != ["key:%d" % KEY_T]: f.append("bind not restored")
	# corrupted data falls back to defaults, never unbound
	Keybinds.deserialize({"fire": ["garbage", "key:-1"], "reload": []})
	if Keybinds.get_bindings(&"fire") != ["mouse:1"]: f.append("corrupt entry did not fall back")
	if Keybinds.get_bindings(&"reload").is_empty(): f.append("empty entry left action unbound")
	Keybinds.deserialize({"dive": ["key:%d" % KEY_ALT], "fire": ["mouse:1"]})
	if InputMap.has_action(&"dive") or Keybinds.serialize().has("dive"): f.append("dive binding must be dropped on load")
	if Keybinds.default_bindings(&"grapple") != ["key:%d" % KEY_Q] or InputMap.has_action(&"lash"):
		f.append("Hook must have a single Q action")
	Keybinds.deserialize({"grapple": ["key:%d" % KEY_E], "lash": ["key:%d" % KEY_T]})
	if Keybinds.get_bindings(&"grapple") != ["key:%d" % KEY_T]:
		f.append("Legacy pull binding was lost")
	# Duplicate across actions in file is dropped.
	Keybinds.deserialize({"jump": ["key:%d" % KEY_Z], "lash": ["key:%d" % KEY_Z]})
	var dup := 0
	for a in Keybinds.ACTIONS:
		if "key:%d" % KEY_Z in Keybinds.get_bindings(a): dup += 1
	if dup > 1: f.append("duplicate binding survived load")

	Keybinds.deserialize(saved)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return f
