extends RefCounted
## Settings instances remain outside the tree. No display or audio backend changes.
const Settings := preload("res://game/core/game_settings.gd")

func run() -> Array:
	var failures := []
	var previous_bindings := Keybinds.serialize()
	Keybinds.reset_all()
	var prefs := Settings.new()
	prefs.path = "user://test_options_visit_%d.cfg" % Time.get_ticks_usec()
	if prefs.get_value(&"gore_pro_max") != true:
		failures.append("Gore Pro Max should default to on")
	prefs.set_value(&"gore", 0.0, false)
	prefs.set_value(&"gore_pro_max", false, false)
	for id in Settings.PRESETS:
		prefs.apply_preset(id, false)
		var distance: float = prefs.get_value(&"gfx_view_distance")
		if distance != Settings.PRESETS[id].get(&"gfx_view_distance", -1.0) or distance < 160.0 or distance > 640.0:
			failures.append("Preset %d has no valid view distance" % id)
	var shadows: float = prefs.get_value(&"gfx_shadow_distance")
	var lod: float = prefs.get_value(&"gfx_lod_bias")
	prefs.set_value(&"gfx_view_distance", 1.0, false)
	if prefs.get_value(&"gfx_view_distance") != 160.0 or prefs.get_value(&"gfx_preset") != Settings.CUSTOM_PRESET:
		failures.append("View distance must clamp to a playable minimum and select Custom")
	if prefs.get_value(&"gfx_shadow_distance") != shadows or prefs.get_value(&"gfx_lod_bias") != lod:
		failures.append("View distance should leave LOD and shadow distance alone")
	prefs.set_value(&"gfx_view_distance", 10000.0, false)
	if prefs.get_value(&"gfx_view_distance") != 640.0:
		failures.append("View distance upper bound")
	prefs.set_value(&"vol_master", 0.25, false)
	prefs.set_value(&"crosshair_style", CrosshairPainter.Style.OFF, false)
	prefs.set_value(&"hints_seen", 3, false)
	prefs.apply_preset(2, false)
	var visit := prefs.options_snapshot()
	prefs.set_value(&"gore_pro_max", true, false)
	if prefs.get_value(&"gore") != 0.0:
		failures.append("Enabling Gore Pro Max must preserve the zero intensity setting")
	prefs.set_value(&"vol_master", 0.0, false)
	prefs.set_value(&"mono_audio", true, false)
	prefs.set_value(&"crosshair_style", 1, false)
	prefs.set_value(&"hints_seen", 0, false)
	prefs.set_value(&"window_mode", 0, false)
	prefs.set_value(&"monitor", 1, false)
	prefs.set_value(&"resolution", Vector2i(1280, 720), false)
	prefs.set_value(&"vsync", true, false)
	prefs.set_value(&"render_scale", 0.5, false)
	prefs.set_value(&"gfx_view_distance", 320.0, false)
	prefs.apply_difficulty(2, false)
	var pad := Keybinds.get_pad_binding(&"reload")
	if not Keybinds.bind(&"jump", 0, "mouse:1", Keybinds.Mode.SWAP).ok:
		failures.append("Could not stage mouse/key swap")
	if not Keybinds.bind(&"jump", Keybinds.MAX_SLOTS, pad, Keybinds.Mode.SWAP).ok:
		failures.append("Could not stage controller swap")
	var edited := prefs.options_snapshot()
	var before := prefs.preview_options_display(visit)
	if before.size() != 3 or prefs._values[&"resolution"] != Vector2i.ZERO:
		failures.append("Display preview did not restore native mode, monitor and resolution")
	if prefs.get_value(&"vol_master") != 0.0 or not prefs.get_value(&"vsync") or Keybinds.serialize() != edited.bindings:
		failures.append("Display preview touched unrelated settings before confirmation")
	prefs.restore_option_values(before)
	if prefs.options_snapshot() != edited:
		failures.append("Canceling undo lost live edits")
	prefs.preview_options_display(visit)
	prefs.restore_options(visit)
	if prefs.options_snapshot() != visit or prefs.get_value(&"gfx_preset") != 2:
		failures.append("Undo lost profile values, preset or bindings")
	var loaded := Settings.new()
	loaded.path = prefs.path
	if prefs.save_settings() != OK or not loaded.load_settings() or loaded.options_snapshot() != visit:
		failures.append("Restored preferences did not survive a save and reload")
	if loaded.get_value(&"gore_pro_max") != false or loaded.get_value(&"gore") != 0.0:
		failures.append("Gore preferences changed during preset selection, undo or reload")
	loaded.reset_category(&"hud", false)
	if loaded.get_value(&"gore_pro_max") != true:
		failures.append("Crosshair and HUD reset must include Gore Pro Max")
	prefs.start_laptop_session()
	var laptop := prefs.options_snapshot()
	prefs.apply_preset(4, false)
	prefs.restore_options(laptop)
	if not prefs.preview_options_display(laptop).is_empty() or prefs.options_snapshot() != laptop:
		failures.append("Laptop visit did not restore its session-only settings")
	if prefs.save_settings() != OK or not loaded.load_settings() or loaded.options_snapshot() != visit:
		failures.append("Laptop undo changed the saved desktop profile")
	Keybinds.deserialize(previous_bindings)
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path + suffix))
	prefs.free()
	loaded.free()
	return failures
