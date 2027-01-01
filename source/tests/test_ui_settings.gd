extends RefCounted
## Headless logic: v2 -> v3 settings migration, new-key persistence, graphics presets / reset categories, crosshair painter and
## preview, run stats / combo breakdown, first-minute hint picking.

const SettingsScript := preload("res://game/core/game_settings.gd")
const P := "user://test_ui_settings.cfg"

func _new_settings() -> Node:
	var s = SettingsScript.new()
	s.path = P
	return s

func run() -> Array:
	var f: Array = []
	var saved := Keybinds.serialize()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P))

	# --- migration: a v2 file with old crosshair alpha and the removed dive binding ---
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 2)
	cfg.set_value("settings", "crosshair_color", Color(1, 0.5, 0, 0.6))
	cfg.set_value("settings", "sensitivity", 1.7)
	cfg.set_value("settings", "sprint_toggle", false)
	cfg.set_value("input", "dive", ["key:%d" % KEY_ALT])
	cfg.set_value("input", "fire", ["mouse:2"])
	cfg.save(P)
	var s = _new_settings()
	if not s.load_settings(): f.append("v2 file did not load")
	if not is_equal_approx(s.get_value(&"sensitivity"), 1.7): f.append("migration lost sensitivity")
	if s.get_value(&"sprint_toggle") != false: f.append("migration lost sprint_toggle")
	if not is_equal_approx(s.get_value(&"crosshair_opacity"), 0.6): f.append("crosshair alpha not moved to opacity")
	if not is_equal_approx(s.get_value(&"crosshair_color").a, 1.0): f.append("crosshair colour alpha not reset")
	if s.get_value(&"gfx_preset") != 1 or s.get_value(&"gfx_motion_blur") != false: f.append("new keys missing defaults")
	if s.get_value(&"hints") != true or s.get_value(&"auto_sprint") != false: f.append("hint/auto-sprint defaults")
	var after := ConfigFile.new()
	after.load(P)
	if int(after.get_value("meta", "version", 0)) != SettingsScript.SETTINGS_VERSION: f.append("file not rewritten as v3")
	if after.has_section_key("input", "dive"): f.append("dive binding not dropped")
	if after.get_value("input", "fire", []) != ["mouse:2"]: f.append("remapped fire lost in migration")
	if InputMap.has_action(&"dive"): f.append("dive action still exists")
	s.free()

	# --- persistence of new keys ---
	s = _new_settings()
	s.set_value(&"auto_sprint", true, false)
	s.set_value(&"bob_scale", 0.2, false)
	s.set_value(&"tilt_scale", 0.0, false)
	s.set_value(&"shake_scale", 0.5, false)
	s.set_value(&"fov_kick_scale", 0.1, false)
	s.set_value(&"crosshair_style", 4, false)
	s.set_value(&"crosshair_gap", 9.0, false)
	s.set_value(&"colorblind", 2, false)
	s.set_value(&"vol_weapons", 0.25, false)
	s.set_value(&"night_mode", true, false)
	s.set_value(&"hud_scale", 9.0, false)   # clamped to 1.6
	s.set_value(&"hints_seen", 5, false)
	s.set_value(&"gfx_aa", 3, false)
	if s.save_settings() != OK: f.append("save failed")
	var s2 = _new_settings()
	s2.load_settings()
	for kv in {&"auto_sprint": true, &"crosshair_style": 4, &"colorblind": 2, &"night_mode": true, &"hints_seen": 5, &"gfx_aa": 3}.keys():
		var want: Variant = {&"auto_sprint": true, &"crosshair_style": 4, &"colorblind": 2, &"night_mode": true, &"hints_seen": 5, &"gfx_aa": 3}[kv]
		if s2.get_value(kv) != want: f.append("%s not persisted" % kv)
	for kv in {&"bob_scale": 0.2, &"tilt_scale": 0.0, &"shake_scale": 0.5, &"fov_kick_scale": 0.1, &"crosshair_gap": 9.0, &"vol_weapons": 0.25, &"hud_scale": 1.6}.keys():
		var want2: float = {&"bob_scale": 0.2, &"tilt_scale": 0.0, &"shake_scale": 0.5, &"fov_kick_scale": 0.1, &"crosshair_gap": 9.0, &"vol_weapons": 0.25, &"hud_scale": 1.6}[kv]
		if not is_equal_approx(float(s2.get_value(kv)), want2): f.append("%s not persisted/clamped" % kv)
	s2.free()

	# --- presets and per-category reset ---
	s.apply_preset(0, false)
	if s.get_value(&"gfx_ssao") != false or s.get_value(&"gfx_aa") != 1 or s.get_value(&"gfx_preset") != 0: f.append("High FPS preset not applied")
	s.apply_preset(2, false)
	if s.get_value(&"gfx_reflections") != true or s.get_value(&"gfx_shadows") != 3 or s.get_value(&"gfx_preset") != 2: f.append("Quality preset not applied")
	s.set_value(&"gfx_ssr", true, false)
	if s.get_value(&"gfx_preset") != 3: f.append("manual gfx change did not switch to Custom")
	if s.get_value(&"gfx_motion_blur") != false: f.append("motion blur must be off by default")
	s.reset_category(&"graphics", false)
	if s.get_value(&"gfx_preset") != 1 or s.get_value(&"gfx_ssr") != false or s.get_value(&"gfx_ssao") != true: f.append("graphics reset")
	if s.get_value(&"auto_sprint") != true: f.append("graphics reset touched controls")
	s.reset_category(&"controls", false)
	if s.get_value(&"auto_sprint") != false: f.append("controls reset")
	if not is_equal_approx(s.get_value(&"bob_scale"), 0.2): f.append("controls reset touched camera")
	s.reset_category(&"camera", false)
	if not is_equal_approx(s.get_value(&"bob_scale"), 1.0): f.append("camera reset")
	s.reset_category(&"audio", false)
	if s.get_value(&"night_mode") != false or not is_equal_approx(s.get_value(&"vol_weapons"), 1.0): f.append("audio reset")
	for cat in SettingsScript.CATEGORIES:
		for k in SettingsScript.CATEGORIES[cat]:
			if not SettingsScript.DEFAULTS.has(k): f.append("category %s lists unknown key %s" % [cat, k])
	s.free()

	# --- crosshair painter ---
	var cfg2 := {&"crosshair_style": 0, &"crosshair_size": 10.0, &"crosshair_gap": 4.0, &"crosshair_thickness": 2.0,
		&"crosshair_opacity": 0.5, &"crosshair_outline": true, &"crosshair_color": Color(1, 0, 0, 1)}
	var c0 := Vector2(100, 50)
	var cross := CrosshairPainter.shapes(cfg2, c0)
	if cross.size() != 8: f.append("cross with outline should have 8 lines, got %d" % cross.size())
	if not is_equal_approx(cross.back()["col"].a, 0.5): f.append("opacity not applied")
	cfg2[&"crosshair_outline"] = false
	if CrosshairPainter.shapes(cfg2, c0).size() != 4: f.append("cross without outline should have 4 lines")
	cfg2[&"crosshair_gap"] = 0.0
	if CrosshairPainter.shapes(cfg2, c0)[0]["a"] != c0 + Vector2.LEFT * 0.0: f.append("gap 0 should start at the centre")
	cfg2[&"crosshair_gap"] = 6.0
	if not is_equal_approx(CrosshairPainter.shapes(cfg2, c0)[1]["a"].x, 106.0): f.append("gap not applied")
	cfg2[&"crosshair_style"] = 1
	if CrosshairPainter.shapes(cfg2, c0).size() != 1 or CrosshairPainter.shapes(cfg2, c0)[0]["kind"] != "dot": f.append("dot style")
	cfg2[&"crosshair_style"] = 2
	if CrosshairPainter.shapes(cfg2, c0)[0]["kind"] != "circle": f.append("circle style")
	cfg2[&"crosshair_style"] = 3
	if CrosshairPainter.shapes(cfg2, c0).size() != 3: f.append("T style has 3 arms")
	cfg2[&"crosshair_style"] = 4
	if CrosshairPainter.shapes(cfg2, c0).size() != 5: f.append("cross+dot has 5 shapes")
	# live preview follows the settings object
	var ps = _new_settings()
	var pv := CrosshairPreview.new()
	pv.settings = ps
	pv.size = Vector2(300, 150)
	var before: int = pv.shape_lists()[0].size()
	ps.set_value(&"crosshair_outline", false, false)
	var after_n: int = pv.shape_lists()[0].size()
	if before != 8 or after_n != 4: f.append("preview does not follow settings (%d -> %d)" % [before, after_n])
	if pv.shape_lists().size() != 2: f.append("preview needs two backgrounds")
	ps.set_value(&"crosshair_style", CrosshairPainter.Style.OFF, false)
	if CrosshairPainter.STYLE_NAMES[CrosshairPainter.Style.OFF] != "Off" or pv.shape_lists() != [[], []]:
		f.append("Off should clear both halves of the crosshair preview")
	var restored = _new_settings()
	if ps.save_settings() != OK or not restored.load_settings() or restored.get_value(&"crosshair_style") != CrosshairPainter.Style.OFF:
		f.append("Crosshair Off must survive profile reload")
	if restored.get_value(&"hitmarker") != true or restored.get_value(&"crosshair_outline") != false:
		f.append("Crosshair Off must preserve hitmarker and appearance settings")
	restored.reset_category(&"hud", false)
	if restored.get_value(&"crosshair_style") != CrosshairPainter.Style.CROSS:
		f.append("HUD reset must restore the default crosshair")
	restored.free()
	pv.free()
	ps.free()

	# --- run stats ---
	var d := RunStats.new_data()
	d["time"] = 10.0
	RunStats.record_award(d, {"name": "Headshot", "points": 100, "total": 100})
	d["time"] = 12.0
	RunStats.record_award(d, {"name": "Barrel", "points": 250, "chain": 2, "total": 350})
	d["time"] = 30.0
	RunStats.record_award(d, {"name": "Kick", "points": 60, "total": 410})
	if d["combos"].size() != 2: f.append("combo grouping: %d groups" % d["combos"].size())
	if RunStats.last_combo(d)["total"] != 60: f.append("last combo")
	if RunStats.best_combos(d)[0]["total"] != 350 or d["best_chain"] != 2: f.append("best combo / chain")
	if d["score"] != 410: f.append("score from award total")
	if RunStats.format_time(125.0) != "2:05": f.append("time format")
	if not "Headshot +100" in RunStats.combo_text(d["combos"][0]) or "chain x2" not in RunStats.combo_text(d["combos"][0]): f.append("combo text")
	if RunStats.rows(d).size() != 5: f.append("summary rows")
	if RunStats.combo_text({}) != "No combo yet": f.append("empty combo text")

	# --- hints ---
	var st := {"run_time": 20.0, "room": 1, "enemy_dist": 2.0, "barrel_dist": 5.0, "glass_dist": 999.0}
	if HintFeed.pick(st, 0, true) != HintFeed.KICK: f.append("kick hint first when enemy close")
	if HintFeed.pick(st, HintFeed.KICK, true) != HintFeed.BARREL: f.append("barrel after kick seen")
	if HintFeed.pick(st, HintFeed.KICK | HintFeed.BARREL, true) != HintFeed.HOOK: f.append("hook after kick+barrel seen")
	st["enemy_dist"] = 80.0
	if HintFeed.pick(st, HintFeed.KICK | HintFeed.BARREL, true) != 0: f.append("hook needs an enemy in range")
	st["enemy_dist"] = 20.0
	if HintFeed.pick(st, HintFeed.KICK | HintFeed.BARREL, true) != HintFeed.HOOK: f.append("hook hint")
	if HintFeed.pick(st, 0, false) != 0: f.append("hints disabled must show nothing")
	st["run_time"] = 200.0
	if HintFeed.pick(st, 0, true) != 0: f.append("no hints after the first minute+")
	st["run_time"] = 20.0
	st["room"] = 2
	if HintFeed.pick(st, 0, true) != 0: f.append("no hints after hall 1")
	if "[" not in HintFeed.text_for(HintFeed.HOOK): f.append("hook hint text lacks key label")

	Keybinds.deserialize(saved)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P))
	return f
