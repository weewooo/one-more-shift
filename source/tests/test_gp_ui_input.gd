extends RefCounted
## GP-UI: pad bindings + remap, settings v4 migration (master volume), pad options, HUD feedback state.

const SettingsScript := preload("res://game/core/game_settings.gd")
const HudFeedbackScript := preload("res://game/ui/hud_feedback.gd")

func run() -> Array:
	var f: Array = []
	var saved := Keybinds.serialize()
	Keybinds.reset_all()

	# --- every gameplay action has a pad binding, defaults come from project.godot ---
	for a in [&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint", &"crouch", &"fire", &"ads", &"reload",
			&"weapon_next", &"grapple", &"kick", &"combat_roll", &"grenade", &"pause", &"look_left", &"look_right", &"look_up", &"look_down"]:
		if not InputMap.has_action(a):
			f.append("missing action " + String(a))
		elif Keybinds.get_pad_binding(a) == "":
			f.append("no pad binding: " + String(a))
	if InputMap.has_action(&"ability_heal") or &"ability_heal" in Keybinds.actions():
		f.append("retired active healing input remains in the action map")
	for expected in [[&"grenade", KEY_E, JOY_BUTTON_DPAD_UP], [&"combat_roll", KEY_V, JOY_BUTTON_RIGHT_STICK]]:
		var action: StringName = expected[0]
		if action not in Keybinds.actions():
			f.append("%s not remappable" % action)
		if ("key:%d" % expected[1]) not in Keybinds.get_bindings(action):
			f.append("unexpected default key for %s" % action)
		if Keybinds.get_pad_binding(action) != "joy:%d" % expected[2]:
			f.append("unexpected default controller button for %s" % action)
	if &"look_left" in Keybinds.actions() or &"pause" in Keybinds.actions(): f.append("hidden actions listed")
	if Keybinds.get_pad_binding(&"jump") != "joy:0": f.append("jump not on A")
	if Keybinds.get_pad_binding(&"fire") != "axis:5:1": f.append("fire not on RT")

	# --- pad bindings do not leak into key/mouse slots; key rebinds keep the pad binding ---
	if "joy:0" in Keybinds.get_bindings(&"jump"): f.append("pad code in keyboard bindings")
	Keybinds.bind(&"jump", 0, "key:%d" % KEY_T)
	if Keybinds.get_pad_binding(&"jump") != "joy:0": f.append("pad binding lost on key rebind")
	Keybinds.reset_all()

	# --- pad remap: conflict swap / reject ---
	var r := Keybinds.bind(&"jump", 2, "joy:2", Keybinds.Mode.REJECT)   # X is reload
	if r["ok"] or r["conflict"] != &"reload": f.append("pad conflict not detected")
	r = Keybinds.bind(&"jump", 2, "joy:2", Keybinds.Mode.SWAP)
	if not r["ok"] or not r["swapped"]: f.append("pad swap failed")
	if Keybinds.get_pad_binding(&"jump") != "joy:2" or Keybinds.get_pad_binding(&"reload") != "joy:0": f.append("pad swap result wrong")
	if Keybinds.bind(&"jump", 0, "joy:4")["ok"]: f.append("pad accepted in kb slot")
	if Keybinds.bind(&"jump", 2, "key:%d" % KEY_T)["ok"]: f.append("key accepted on pad slot")
	if Keybinds.bind(&"jump", 2, "joy:99")["ok"] or Keybinds.bind(&"jump", 2, "axis:9:1")["ok"]: f.append("invalid pad code accepted")
	# trigger / stick can be bound too
	if not Keybinds.bind(&"reload", 2, "axis:4:1", Keybinds.Mode.SWAP)["ok"]: f.append("trigger bind failed")
	if Keybinds.label("axis:5:1") != "Pad RT" or Keybinds.label("joy:0") != "Pad A": f.append("pad labels")

	# --- persistence roundtrip of pad + kb ---
	var ser := Keybinds.serialize()
	Keybinds.reset_all()
	if Keybinds.get_pad_binding(&"jump") != "joy:0": f.append("reset_all keeps pad remap")
	Keybinds.deserialize(ser)
	if Keybinds.get_pad_binding(&"jump") != "joy:2" or Keybinds.get_pad_binding(&"reload") != "axis:4:1": f.append("pad remap not restored")
	# corrupted: duplicate pad code falls back to defaults, no duplicates remain
	var bad := Keybinds.serialize()
	bad["pad_jump"] = "joy:7"
	bad["pad_sprint"] = "joy:7"
	Keybinds.deserialize(bad)
	var seen := {}
	for a in Keybinds.actions():
		var p := Keybinds.get_pad_binding(a)
		if p != "" and seen.has(p): f.append("duplicate pad binding after load: " + p)
		seen[p] = true
	# old save without pad keys -> defaults
	Keybinds.deserialize({"jump": ["key:%d" % KEY_SPACE]})
	if Keybinds.get_pad_binding(&"fire") != "axis:5:1": f.append("old save lost pad defaults")

	# --- settings: defaults, pad keys, v3 -> v4 volume migration ---
	var path := "user://test_gp_ui.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not is_equal_approx(float(SettingsScript.DEFAULTS[&"vol_master"]), 0.35): f.append("master default not 0.35")
	if SettingsScript.DEFAULTS.get(&"pad_sensitivity") != 1.0 or SettingsScript.DEFAULTS.get(&"aim_assist_pad") != true: f.append("pad defaults")
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("settings", "vol_master", 0.8)
	cfg.save(path)
	var s = SettingsScript.new()
	s.path = path
	s.load_settings()
	if not is_equal_approx(s.get_value(&"vol_master"), 0.35): f.append("old default master 0.8 not migrated")
	var s2 = SettingsScript.new()
	s2.path = path
	s2.load_settings()   # file was re-saved as v4
	s2.set_value(&"vol_master", 0.8, false)
	s2.save_settings()
	var s3 = SettingsScript.new()
	s3.path = path
	s3.load_settings()
	if not is_equal_approx(s3.get_value(&"vol_master"), 0.8): f.append("v4 explicit 0.8 was rescaled again")
	cfg = ConfigFile.new()
	cfg.set_value("meta", "version", 3)
	cfg.set_value("settings", "vol_master", 0.5)
	cfg.save(path)
	var s4 = SettingsScript.new()
	s4.path = path
	s4.load_settings()
	if not is_equal_approx(s4.get_value(&"vol_master"), 0.5): f.append("custom master changed by migration")
	s4.set_value(&"pad_sensitivity", 9.0, false)
	if not is_equal_approx(s4.get_value(&"pad_sensitivity"), 3.0): f.append("pad_sensitivity not clamped")
	for x in [s, s2, s3, s4]:
		x.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# --- HUD feedback state ---
	var fb = HudFeedbackScript.new()
	fb.on_damaged(30.0)
	if fb.flash < 0.5: f.append("damage flash too weak")
	var big: float = fb.flash
	fb.flash = 0.0
	fb.on_damaged(5.0)
	if fb.flash >= big: f.append("flash not scaled by amount")
	fb.tick(1.0)
	if fb.flash != 0.0: f.append("flash did not decay")
	fb.on_health(20.0, 100.0)
	if fb.low <= 0.2: f.append("low hp not detected")
	fb.on_health(80.0, 100.0)
	if fb.low != 0.0: f.append("low hp stuck")
	fb.on_grenade_cooldown(5.0, 12.0)
	if fb.grenade_remaining != 5.0 or fb.grenade_total != 12.0 or fb.ready_flash != 0.0:
		f.append("grenade cooldown HUD out of sync")
	fb.on_grenade_cooldown(0.0, 12.0)
	if fb.ready_flash <= 0.0: f.append("no ready flash")
	fb.on_died()
	fb.tick(2.0)
	if not fb.dead or fb.death_t < 1.9: f.append("death state")
	fb.on_damaged(50.0)
	if fb.flash != 0.0: f.append("flash while dead")
	fb.free()

	Keybinds.deserialize(saved)
	return f
