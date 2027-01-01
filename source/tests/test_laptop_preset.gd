extends RefCounted

const Settings := preload("res://game/core/game_settings.gd")

func run() -> Array:
	var failures := []
	var bindings := Keybinds.serialize()
	var s := Settings.new()
	s.path = "user://laptop_%d.cfg" % Time.get_ticks_usec()
	if Settings.PRESET_NAMES.slice(0, 6) != ["Low", "Medium", "High", "Custom", "Ultra", "Competitive"] or s.get_value(&"gfx_preset") != 1:
		failures.append("legacy presets or startup default changed")
	if Settings.PRESET_ORDER.count(6) != 1 or Settings.PRESET_NAMES[6] != "Laptop" or FxQuality.NAMES[6] != "low":
		failures.append("Laptop is unavailable or uses the wrong pool")
	s.set_value(&"fps_cap", 120, false)
	s.set_value(&"gfx_gamma", 1.1, false)
	s.apply_preset(4, false)
	s.apply_preset(6, false)
	for key in Settings.GFX_KEYS:
		if not Settings.PRESETS[6].has(key) or (key != &"render_scale" and s.get_value(key) != Settings.PRESETS[6][key]):
			failures.append("Ultra setting survived Laptop switch " + String(key))
	# 540 lines of 3D whatever the screen has: headless stands for 1920x1080.
	if s.get_value(&"render_scale") != 0.5 or s.get_value(&"gfx_shadows") != 0 or s.get_value(&"gfx_particles") != 0.25:
		failures.append("Laptop budget")
	if s.get_value(&"fps_cap") != 120 or s.get_value(&"gfx_gamma") != 1.1:
		failures.append("Laptop changed calibration or frame cap")
	var loaded := Settings.new()
	loaded.path = s.path
	if s.save_settings() != OK or not loaded.load_settings() or loaded.get_value(&"gfx_preset") != 6 or loaded.get_value(&"render_scale") != 0.5:
		failures.append("Laptop did not survive reload")
	loaded.set_value(&"gfx_aa", 4, false)
	if loaded.get_value(&"gfx_preset") != Settings.CUSTOM_PRESET or loaded.get_value(&"gfx_particles") != 0.25:
		failures.append("manual settings did not preserve the Laptop budget")
	loaded.set_value(&"resolution", Vector2i.ZERO, false)
	loaded.set_value(&"monitor", 1, false)
	loaded.set_value(&"window_mode", 0, false)
	loaded.apply_preset(4)
	loaded.start_laptop_session()
	if loaded.get_value(&"gfx_preset") != 6 or loaded.get_value(&"resolution") != Vector2i(1280, 720) or loaded.get_value(&"render_scale") != 0.75:
		failures.append("temporary Laptop session did not start at 720p")
	if loaded.get_value(&"monitor") != 1 or loaded.get_value(&"window_mode") != 0:
		failures.append("Laptop session changed display selection")
	loaded.set_value(&"gfx_particles", 0.5, false)
	loaded.set_value(&"scope_sensitivity", 1.35)
	if not s.load_settings() or s.get_value(&"gfx_preset") != 4 or s._values[&"resolution"] != Vector2i.ZERO or s.get_value(&"gfx_particles") != 1.0:
		failures.append("temporary settings overwrote saved graphics")
	if not is_equal_approx(s.get_value(&"scope_sensitivity"), 1.35):
		failures.append("unrelated control change lost in Laptop session")
	# A file from an older version: a named preset takes the values of this one, Custom keeps every single value.
	for id: int in [4, Settings.CUSTOM_PRESET]:
		var cfg := ConfigFile.new()
		cfg.set_value("meta", "version", Settings.SETTINGS_VERSION)
		for pair: Array in [["gfx_preset", id], ["gfx_ssil", true], ["gfx_ssr", true], ["gfx_dof", true], ["gfx_fog_quality", 2], ["gfx_gamma", 1.1]]:
			cfg.set_value("settings", pair[0], pair[1])
		cfg.save(s.path)
		var old := Settings.new()
		old.path = s.path
		var kept := id == Settings.CUSTOM_PRESET
		if not old.load_settings() or old._values[&"gfx_preset"] != id or old._values[&"gfx_ssil"] != kept or old._values[&"gfx_ssr"] != kept or old._values[&"gfx_dof"] != kept \
				or old._values[&"gfx_fog_quality"] != (2 if kept else 1) or old._values[&"gfx_gamma"] != 1.1:
			failures.append("old file with preset %d" % id)
		old.free()
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(s.path + suffix))
	Keybinds.deserialize(bindings)
	loaded.free()
	s.free()
	return failures
