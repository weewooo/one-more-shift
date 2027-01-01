extends Node
## Silent GUI test only.
var failures := 0
var tag := ""
var options: OptionsMenu

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("MATRIX FAIL ", message)
		failures += 1

func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	check(image.save_png("user://%s_%s.png" % [tag, label]) == OK, "capture " + label)

func preset() -> Control:
	return options.rows[&"gfx_preset"].control

func shown() -> int:
	return OptionsMenu.QUALITY[preset().selected]

func visible_button(button: Control) -> bool:
	return button.is_visible_in_tree() and get_viewport().get_visible_rect().encloses(button.get_global_rect())

func _ready() -> void:
	if not OS.get_user_data_dir().replace("\\", "/").contains("/oms-preset-qa-") or DisplayApplier.headless():
		printerr("Requires private desktop and temporary APPDATA with oms-preset-qa- prefix.")
		get_tree().quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var id := 2 if args.has("--high") else 0
	var res := Vector2i(2560, 1440) if args.has("--1440") else Vector2i(1280, 720)
	tag = GameSettings.PRESET_NAMES[id] + str(res.y)
	var initial: int = GameSettings.get_value(&"gfx_preset")
	print("MATRIX boot ", tag, " preset=", initial, " resolution=", GameSettings.get_value(&"resolution"))
	if args.has("--verify"):
		check(initial == id and GameSettings.get_value(&"resolution") == res, "settings at relaunch")
	else:
		GameSettings.set_value(&"resolution", res, false)
	get_tree().set_meta(&"training_mode", true)
	var room := preload("res://game/main.tscn").instantiate()
	room.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(room)
	var ui := room.get_node("UI") as UiRoot
	await frames(50)
	ui.open_pause()
	ui._open_options()
	options = ui.options
	options.show_group("Picture")
	await frames(6)
	var menu := preset()
	print("MATRIX choices ", menu.items)
	check(visible_button(menu), "preset outside viewport")
	if not args.has("--verify"):
		menu._pick(OptionsMenu.QUALITY.find(id))
		await frames(10)
	check(shown() == id, "selected id")
	for key in GameSettings.PRESETS[id]:
		check(GameSettings.get_value(key) == GameSettings.PRESETS[id][key], "mismatch " + String(key))
	await shot("graphics")
	var page := options._scroll
	var last := options.find_child("MoreSettings", true, false) as Button
	last.grab_focus()
	await frames(8)
	check(visible_button(last) and page.get_global_rect().encloses(last.get_global_rect()) and visible_button(options._reset), "last row or reset unreachable")
	await shot("bottom")
	preset().grab_focus()
	await frames(8)
	check(page.get_global_rect().encloses(preset().get_global_rect()), "focus did not return to top")
	if not args.has("--verify"):
		GameSettings.set_value(&"gfx_particles", 0.6)
		check(shown() == GameSettings.CUSTOM_PRESET, "Custom did not sync")
		preset()._pick(OptionsMenu.QUALITY.find(id))
		await frames(10)
		options._risky(&"resolution", Vector2i(1600, 900))
		await frames(8)
		check(options._confirm.visible, "missing display prompt")
		options.tick(60.0)
		await frames(10)
		check(not options._confirm.visible and GameSettings.get_value(&"resolution") == res, "display revert")
	options.request_close()
	ui.resume()
	await frames(100)
	var vp := get_viewport()
	var q := FxDirector.quality
	var env := vp.find_world_3d().environment
	print("MATRIX ", tag, " ", DisplayApplier.effective_report(), " size=", vp.get_visible_rect().size,
		" TAA=", vp.use_taa, " screenAA=", vp.screen_space_aa, " scale=", vp.scaling_3d_scale,
		" aniso=", vp.anisotropic_filtering_level, " LOD=", vp.mesh_lod_threshold, " mip=", vp.texture_mipmap_bias)
	print("MATRIX effects base=", q.preset_name, " particles=", q.particle_scale, " decals=", q.decal_max,
		" shadow_distance=", q.shadow_distance, " ssr=", env.ssr_enabled, " ssao=", env.ssao_enabled,
		" ssil=", env.ssil_enabled, " volfog=", env.volumetric_fog_enabled, " glow=", env.glow_enabled)
	check(Vector2i(vp.get_visible_rect().size) == res, "viewport size")
	check(vp.use_taa == (id == 2) and vp.screen_space_aa == (1 if id == 0 else 0), "AA")
	check(q.particle_scale == GameSettings.get_value(&"gfx_particles") and q.decal_max == GameSettings.get_value(&"gfx_decals"), "FX limits")
	# Verify the live renderer against the selected preset after applying or restarting.
	var effects := {"ssr": &"gfx_ssr", "ssil": &"gfx_ssil", "ssao": &"gfx_ssao", "volumetric_fog": &"gfx_volfog"}
	for attr: String in effects:
		var expected: bool = GameSettings.PRESETS[id][effects[attr]]
		check(env.get(attr + "_enabled") == expected, "%s expected %s" % [attr, expected])
	await shot("room")
	await frames(50)
	var ms: Array[float] = []
	var then := Time.get_ticks_usec()
	for i in 360:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - then) / 1000.0)
		then = now
	ms.sort()
	print("MATRIX ", tag, " n=", ms.size(), " mean_ms=%.2f median_ms=%.2f p99_ms=%.2f" % [ms.reduce(func(a, b): return a + b) / ms.size(), ms[180], ms[356]], " failures=", failures)
	get_tree().quit(int(failures > 0))
