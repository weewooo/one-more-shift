extends Node
## Run in an isolated profile. In a GUI use tools/bg.ps1 with --resolution 2560x1440.
var failures: Array[String] = []
var builds := 0
var gui := DisplayServer.get_name() != "headless"
var tag := OS.get_environment("SW_RENDER_TAG").validate_filename()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var vp := get_viewport()
	if not gui:
		FxDirector.visuals = true
		FxDirector._build()
	else:
		GameSettings.set_value(&"fps_cap", 60, false)
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.64, 0.6)
	env.ambient_light_energy = 0.5
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var lamp := SpotLight3D.new()
	lamp.light_energy = 0.0
	lamp.shadow_enabled = true
	add_child(lamp)
	if gui:
		ChunkMats.warm()
		var dock := (load("res://game/world/chunks/loading_dock.tscn") as PackedScene).instantiate() as ChunkBase
		dock.build_static()
		add_child(dock)
		dock.build_dynamic()
		set_meta(&"fx_biome", dock.fx_biome())
	var cam := Camera3D.new()
	cam.fov = 80.0
	add_child(cam)
	cam.position = Vector3(0, 1.7, -1)
	cam.look_at(Vector3(0, 2.5, -12.5))
	cam.current = true
	FxDirector._scene = null
	FxDirector._scan_t = 0.3
	await _frames(2)
	_check(FxDirector._world == we, "new scene waited for player poll before grading")
	var dark := LutBuilder.grade(Color(1.0 / 15.0, 1.0 / 15.0, 1.0 / 15.0), FxDirector.profile)
	_check(dark.get_luminance() > 0.01, "second neutral LUT entry lost shadow detail")
	_check(FxDirector.quality.volfog_depth == FxQuality.load_preset("high").volfog_depth, "fog grid differs from resource")
	await _frames(1)
	if gui:
		await _shot("taa")
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is FxPools:
			builds += 1)
	GameSettings.set_value(&"gfx_aa", 0, false)
	GameSettings.set_value(&"gfx_msaa", 2, false)
	await _frames(3)
	_check(vp.msaa_3d == Viewport.MSAA_4X, "MSAA 4x lost")
	_check(builds == 0, "AA rebuilt particle pools")
	if gui:
		await _shot("msaa")
	GameSettings.set_value(&"gfx_msaa", 0, false)
	GameSettings.set_value(&"render_scale", 0.6, false)
	GameSettings.set_value(&"gfx_aa", 3, false)
	await _frames(3)
	_check(is_equal_approx(vp.scaling_3d_scale, 1.0), "FSR 2 native lost resolution")
	_check(not vp.use_taa, "FSR 2 + TAA")
	if gui:
		await _shot("native")
	GameSettings.set_value(&"gfx_upscaler", 2, false)
	await _frames(3)
	_check(is_equal_approx(vp.scaling_3d_scale, 0.6), "FSR 2 upscaler lost render scale")
	GameSettings.set_value(&"gfx_aa", 2, false)
	GameSettings.set_value(&"gfx_upscaler", 0, false)
	GameSettings.set_value(&"render_scale", 1.0, false)
	GameSettings.set_value(&"gfx_shadows", 0, false)
	await _frames(3)
	_check(not sun.shadow_enabled and not lamp.shadow_enabled, "shadow off still casts shadows")
	GameSettings.set_value(&"gfx_shadows", 2, false)
	GameSettings.set_value(&"post_processing", false, false)
	await _frames(3)
	_check(sun.shadow_enabled and lamp.shadow_enabled, "shadows failed to return")
	_check(not env.glow_enabled and not env.volumetric_fog_enabled and not env.adjustment_enabled, "post off leaves environment passes")
	_check(not FxDirector.screen._rect.is_visible_in_tree(), "post off leaves screen pass")
	_check(not FxDirector.screen.is_processing(), "post off still updates uniforms")
	GameSettings.set_value(&"colorblind", 1, false)
	await _frames(3)
	_check(FxDirector.screen._rect.is_visible_in_tree(), "post off suppresses accessibility correction")
	GameSettings.set_value(&"colorblind", 0, false)
	GameSettings.set_value(&"post_processing", true, false)
	await _frames(3)
	_check(env.glow_enabled and env.volumetric_fog_enabled and env.adjustment_enabled, "post failed to return")
	await _turn_test(cam)
	_check(builds == 0, "image changes rebuilt pools")
	print("SW_RENDER image-setting pool builds=", builds)
	builds = 0
	var start := Time.get_ticks_usec()
	GameSettings.apply_preset(5, false)
	var dispatch := Time.get_ticks_usec() - start
	await _frames(3)
	print("SW_RENDER Competitive dispatch_us=", dispatch, " pool builds=", builds, " slots=", FxDirector.pools.slot_total())
	_check(builds <= 1, "preset rebuilt pools more than once")
	_check(FxDirector.quality.preset_name == "Low", "Competitive does not use low-cost pools")
	if gui:
		await _shot("competitive")
	else:
		failures.append_array(preload("res://tests/test_fx.gd").new().run())
		_check_idle_fx()
		_check_rebase()
	var prior := builds
	GameSettings.set_value(&"gfx_aa", 4, false)
	await _frames(3)
	_check(builds == prior and FxDirector.quality.preset_name == "Low", "editing AA changed the Competitive particle budget")
	print("SW_RENDER failures=", failures)
	AudioDirector.quit_game(0 if failures.is_empty() else 1)

func _check_rebase() -> void:
	var shift := Vector3(2500, 0, -19)
	var here := Vector3(2, 1, -3)
	var at := shift + here
	var decal := FxDirector.decals.add("hole", at, Vector3.UP, 0.1)
	var fire := FxDirector.pools.emit("fireball", at)
	var smoke := FxDirector.pools.emit("smoke_column", at)
	var spark := FxDirector.pools.emit("spark", at)
	var muzzle := FxDirector.muzzle._lights[0]
	var blast := FxDirector.explosions._lights[0]
	# The real casing pool is intentionally empty on a headless server.
	var shell := RigidBody3D.new()
	shell.freeze = true
	shell.top_level = true
	FxDirector.muzzle.add_child(shell)
	var mesh := Node3D.new()
	shell.add_child(mesh)
	mesh.position = Vector3.UP
	for lamp: Node3D in [muzzle, blast, shell]:
		lamp.visible = true
		lamp.global_position = at
	FxDirector._shot_pending = true
	FxDirector.rebase_world(shift)
	_check(FxDirector._pending_shift == shift, "deferred hit offset lost")
	FxDirector._shot_pending = false
	FxDirector._pending_shift = Vector3.ZERO
	for effect: Node3D in [decal, fire, smoke, spark, muzzle, blast, shell]:
		_check(effect.global_position.is_equal_approx(here), "rebase missed %s" % effect.name)
	_check(mesh.global_position.is_equal_approx(here + Vector3.UP), "shell shifted twice")
	_check(fire.local_coords and smoke.local_coords and not spark.emitting, "particle rebase")
	shell.free()

func _check_idle_fx() -> void:
	var screen := ScreenFx.new()
	add_child(screen)
	var q := FxQuality.load_preset("low")
	q.vignette = 0.0
	screen.configure(q)
	_check(not screen.is_processing() and not screen._rect.visible, "neutral post pass still active")
	screen.hit_pulse()
	_check(screen.is_processing(), "idle hit pulse did not wake")
	screen._process(0.3)
	screen.shock(Vector2.ONE * 0.5, 1.0)
	_check(screen.is_processing(), "idle shock did not wake")
	screen._process(0.5)
	_check(not screen.is_processing() and not screen._rect.visible, "shock failed to settle")
	screen.set_health(10.0, 100.0)
	screen._process(0.5)
	_check(not screen.is_processing() and screen._rect.visible, "static low health vignette")
	screen.set_health(100.0, 100.0)
	_check(screen.is_processing(), "healing did not wake fade")
	screen._process(0.5)
	_check(not screen.is_processing() and not screen._rect.visible, "healing failed to settle")
	screen.free()

func _turn_test(cam: Camera3D) -> void:
	var initial := cam.rotation
	var screen := FxDirector.screen
	for enabled in [false, true]:
		GameSettings.set_value(&"gfx_motion_blur", enabled, false)
		cam.rotation = initial + Vector3(0, 0.12, 0)
		await _frames(8)
		for step in [3, 2, 1, 0]:
			cam.rotation = initial + Vector3(0, step * 0.03, 0)
			if gui:
				await RenderingServer.frame_post_draw
			else:
				await _frames(1)
		var radius := (screen._blur_uv * get_viewport().get_visible_rect().size).length()
		print("SW_RENDER motion enabled=", enabled, " radius_px=", radius)
		_check(radius > 0.0 and radius <= 3.01 if enabled else radius == 0.0, "turn blur strength")
		if gui:
			_save("turn_on" if enabled else "turn_off")
	await _frames(3)
	_check(screen._blur_uv.is_zero_approx(), "blur persists at rest")
	GameSettings.set_value(&"motion_scale", 0.0, false)
	await _frames(3)
	cam.rotation = initial + Vector3(0, 0.04, 0)
	await _frames(1)
	_check(screen._blur_uv.is_zero_approx(), "motion disabled but turn blur still visible")
	cam.rotation = initial
	GameSettings.set_value(&"motion_scale", 1.0, false)
	GameSettings.set_value(&"gfx_motion_blur", false, false)

func _shot(label: String) -> void:
	var rid := get_viewport().get_viewport_rid()
	await _frames(70)
	var samples := PackedFloat32Array()
	for i in 45:
		await get_tree().process_frame
		samples.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	samples.sort()
	await RenderingServer.frame_post_draw
	_save(label)
	print("SW_RENDER ", label, " msaa=", get_viewport().msaa_3d, " scale=", get_viewport().scaling_3d_scale, " median_gpu_ms=", samples[22], " p95_gpu_ms=", samples[42])

func _save(label: String) -> void:
	var frame := get_viewport().get_texture().get_image()
	_check(frame.get_size() == Vector2i(2560, 1440), "wrong capture resolution")
	var out := "res://docs/reports/SWARM/render/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	_check(frame.save_jpg(out + tag + "_" + label + ".jpg", 0.96) == OK, "failed to save " + label)
