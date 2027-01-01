extends SceneTree
## R42. Run with an isolated APPDATA and --headless --audio-driver Dummy -s tests/sw_access.gd.

const Settings := preload("res://game/core/game_settings.gd")
var failures: Array[String] = []
var checks := 0

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _matches(action: StringName, code: String, device: int) -> bool:
	var event := Keybinds.decode(code)
	event.device = device
	if event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventKey:
		event.pressed = true
	if event is InputEventKey:
		event.keycode = event.physical_keycode
	return event.is_action_pressed(action)

func _check_profile(note: String) -> void:
	var seen := {}
	for action in Keybinds.actions():
		var codes := Keybinds.get_bindings(action)
		_check(not codes.is_empty(), "%s left %s without a key or mouse binding" % [note, action])
		var pad := Keybinds.get_pad_binding(action)
		if pad != "":
			codes.append(pad)
		else:
			_check(Keybinds.default_pad(action) == "", "%s lost %s controller binding" % [note, action])
		for code in codes:
			_check(not seen.has(code) and Keybinds.is_bindable(code), "%s duplicated or reserved %s" % [note, code])
			seen[code] = action

func _init() -> void:
	_run.call_deferred()

func _pad_profile(path: String, remaps: Dictionary) -> void:
	var old := ConfigFile.new()
	old.set_value("meta", "version", 4)
	old.set_value("settings", "ads_sensitivity", 0.63)
	old.set_value("settings", "pad_sensitivity", 1.35)
	old.set_value("settings", "aim_assist_pad", false)
	old.set_value("settings", "fov", 103.0)
	for action in remaps:
		old.set_value("input", action, remaps[action])
	_check(old.save(path) == OK, "Could not write legacy controller profile")
	var legacy := Settings.new()
	legacy.path = path
	_check(legacy.load_settings(), "Could not migrate controller profile")
	_check(legacy.get_value(&"pad_curve_mode") == 0, "Previous look curve changed")
	_check(is_equal_approx(legacy.get_value(&"pad_deadzone"), 0.14), "Previous right-stick deadzone changed")
	_check(is_equal_approx(legacy.get_value(&"pad_ads_sensitivity"), 0.63), "Shared ADS speed did not migrate to pad")
	_check(Keybinds.serialize() == remaps, "Controller upgrade lost bindings")
	legacy.set_value(&"pad_curve_mode", 1, false)
	legacy.set_value(&"pad_deadzone", 0.09, false)
	legacy.set_value(&"pad_ads_sensitivity", 0.42, false)
	_check(legacy.save_settings() == OK, "Could not save Linear look")
	legacy.free()
	var fresh := Settings.new()
	fresh.path = path
	_check(fresh.load_settings(), "Could not load Linear look")
	_check(fresh.get_value(&"pad_curve_mode") == 1, "Linear preset did not persist")
	_check(is_equal_approx(fresh.get_value(&"pad_deadzone"), 0.09), "Deadzone did not persist")
	_check(is_equal_approx(fresh.get_value(&"pad_ads_sensitivity"), 0.42), "Controller ADS did not persist")
	_check(is_equal_approx(fresh.get_value(&"ads_sensitivity"), 0.63), "Controller ADS altered mouse ADS")
	_check(is_equal_approx(fresh.get_value(&"pad_sensitivity"), 1.35), "Linear changed hip fire sensitivity")
	_check(fresh.get_value(&"aim_assist_pad") == false and fresh.get_value(&"fov") == 103.0, "Linear changed assist or FOV")
	fresh.set_value(&"pad_curve_mode", 0, false)
	_check(is_equal_approx(fresh.get_value(&"pad_ads_sensitivity"), 0.42), "Curve switch lost controller tuning")
	fresh.set_value(&"pad_deadzone", 1.0, false)
	_check(fresh.get_value(&"pad_deadzone") == 0.5, "Unsafe radial deadzone")
	fresh.set_value(&"pad_ads_sensitivity", 5.0, false)
	_check(fresh.get_value(&"pad_ads_sensitivity") == 2.0, "Controller ADS out of range")
	fresh.reset_category(&"camera", false)
	for key in [&"pad_curve_mode", &"pad_sensitivity", &"pad_ads_sensitivity", &"pad_deadzone", &"aim_assist_pad"]:
		_check(fresh.get_value(key) == Settings.DEFAULTS[key], "Camera reset missed " + str(key))
	_check(Keybinds.serialize() == remaps, "Controller reset changed bindings")
	fresh.free()

func _run() -> void:
	Keybinds.reset_all()
	var defaults := Keybinds.serialize()
	_check(not InputMap.has_action(&"ability_heal") and &"grenade" in Keybinds.actions(), "Heal was not replaced by grenade")
	_check(_matches(&"grenade", "key:%d" % KEY_E, 0) and _matches(&"grenade", "joy:11", 1), "Grenade defaults are missing")
	Keybinds.deserialize({"ability_heal": ["key:%d" % KEY_H, "mouse:8"], "pad_ability_heal": "joy:4"})
	_check(_matches(&"grenade", "key:%d" % KEY_H, 0) and _matches(&"grenade", "mouse:8", 0) and _matches(&"grenade", "joy:4", 1), "Old heal remaps did not migrate")
	_check(not Keybinds.serialize().has("ability_heal") and not Keybinds.serialize().has("pad_ability_heal"), "Retired heal action saved again")
	Keybinds.deserialize({"ability_heal": ["key:%d" % KEY_H], "grenade": ["key:%d" % KEY_T], "pad_ability_heal": "joy:4"})
	_check(_matches(&"grenade", "key:%d" % KEY_T, 0) and _matches(&"grenade", "joy:4", 0), "Per-device grenade migration failed")
	Keybinds.reset_all()
	_check(&"combat_roll" in Keybinds.actions(), "Roll is missing from Controls")
	_check(_matches(&"combat_roll", "key:%d" % KEY_V, 0), "V does not roll")
	for id in [0, 1]:
		_check(_matches(&"combat_roll", "joy:8", id), "R3 does not roll on pad %d" % id)
	# A pre-roll profile may have assigned V and R3 to another action.
	Keybinds.deserialize({"jump": ["key:%d" % KEY_V], "pad_jump": "joy:8"})
	_check(_matches(&"jump", "key:%d" % KEY_V, 0) and _matches(&"jump", "joy:8", 1), "Roll replaced old custom bindings")
	_check(_matches(&"combat_roll", "key:%d" % KEY_SPACE, 0) and _matches(&"combat_roll", "joy:0", 1), "Roll failed to take free jump bindings")
	Keybinds.reset_action(&"combat_roll")
	_check(Keybinds.serialize() == defaults, "Roll reset did not restore unique defaults")
	_check(Keybinds.bind(&"combat_roll", 0, "key:%d" % KEY_Z).ok, "Roll key remap failed")
	_check(Keybinds.bind(&"combat_roll", 2, "joy:4", Keybinds.Mode.SWAP).ok and _matches(&"combat_roll", "joy:4", 0), "Roll controller remap failed")
	_check(Keybinds.bind(&"grapple", 0, "mouse:8").ok, "Hook did not accept Mouse 4")
	_check(Keybinds.bind(&"kick", 1, "mouse:9").ok, "Kick did not accept Mouse 5")
	_check(Keybinds.bind(&"weapon_pickup", 0, "mouse:4", Keybinds.Mode.SWAP).swapped, "Wheel swap failed")
	_check(Keybinds.bind(&"jump", 2, "axis:5:1", Keybinds.Mode.SWAP).swapped, "RT and A swap failed")
	var expected := Keybinds.serialize()
	var writer := Settings.new()
	writer.path = "user://sw_access_%d.cfg" % OS.get_process_id()
	_check(writer.save_settings() == OK, "Could not save bindings")
	Keybinds.reset_all()
	_check(Keybinds.serialize() == defaults, "Reset all did not restore defaults")
	var reader := Settings.new()
	reader.path = writer.path
	_check(reader.load_settings(), "Could not load bindings")
	_check(Keybinds.serialize() == expected, "Bindings changed across settings reload")
	_check(_matches(&"grapple", "mouse:8", 0) and _matches(&"kick", "mouse:9", 0), "Mouse side buttons lost")
	_check(_matches(&"weapon_pickup", "mouse:4", 0) and _matches(&"weapon_prev", "key:%d" % KEY_G, 0), "Wheel swap lost")
	for id in [0, 1]:
		_check(_matches(&"jump", "axis:5:1", id) and _matches(&"fire", "joy:0", id), "Pad %d cannot use swapped RT and A after reload" % id)
	_pad_profile(writer.path, expected)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(writer.path))
	writer.free()
	reader.free()

	Keybinds.reset_all()
	for hidden in Keybinds.HIDDEN_ACTIONS:
		var reserved := Keybinds.get_pad_binding(hidden)
		_check(not Keybinds.bind(&"fire", 2, reserved, Keybinds.Mode.SWAP).ok, "Fire accepted %s reserved for %s" % [reserved, hidden])
		Keybinds.reset_all()

	_check(Keybinds.bind(&"fire", 0, "mouse:2", Keybinds.Mode.SWAP).swapped, "Fire and ADS swap failed")
	_check(Keybinds.bind(&"fire", 2, "axis:4:1", Keybinds.Mode.SWAP).swapped, "LT and RT swap failed")
	Keybinds.reset_action(&"fire")
	_check(Keybinds.get_bindings(&"fire") == ["mouse:1"] and Keybinds.get_pad_binding(&"fire") == "axis:5:1", "Fire row reset did not restore defaults")
	_check("mouse:1" not in Keybinds.get_bindings(&"ads"), "Fire row reset duplicates Mouse 1 on ADS")
	_check(Keybinds.get_pad_binding(&"ads") != "axis:5:1", "Fire row reset duplicates RT on ADS")

	# Pre-pickup profiles could freely use G and D-pad Down for another action.
	Keybinds.deserialize({"jump": ["key:%d" % KEY_G], "pad_jump": "joy:12"})
	_check(not Keybinds.get_bindings(&"weapon_pickup").is_empty() and Keybinds.find_conflict(&"weapon_pickup", Keybinds.get_bindings(&"weapon_pickup")[0]) == &"", "Old profile leaves pickup without a unique keyboard binding")
	_check(Keybinds.get_pad_binding(&"weapon_pickup") != "" and Keybinds.find_conflict(&"weapon_pickup", Keybinds.get_pad_binding(&"weapon_pickup")) == &"", "Old profile leaves pickup without a unique pad binding")
	_check(_matches(&"jump", "joy:12", 0) and _matches(&"jump", "key:%d" % KEY_G, 0), "Old jump remap changed")
	_check_profile("Pre-pickup save")
	Keybinds.deserialize({"jump": ["joy:0"], "pad_fire": "axis:2:-1", "pad_ads": 1, "grapple": ["mouse:01"]})
	_check(Keybinds.serialize() == defaults, "Wrong-type or reserved entries did not fall back to defaults")
	Keybinds.deserialize({"jump": ["key:71"], "weapon_pickup": ["mouse:1"], "fire": ["mouse:2"]})
	_check_profile("Three displaced keys")
	Keybinds.reset_action(&"weapon_pickup")
	_check_profile("Pickup row reset")
	_check(Keybinds.get_bindings(&"weapon_pickup") == ["key:71"], "Reset did not reclaim G")
	Keybinds.reset_all()
	for suite in ["test_settings", "test_settings_migration", "test_gp_ui_input", "test_ui_settings"]:
		var result: Variant = load("res://tests/%s.gd" % suite).new().run()
		_check(result is Array and result.is_empty(), "%s: %s" % [suite, result])
	for failure in failures:
		printerr("FAIL ", failure)
	print("SW-ACCESS: %d / %d passed" % [checks - failures.size(), checks])
	root.get_node("AudioDirector").quit_game(0 if failures.is_empty() else 1)
