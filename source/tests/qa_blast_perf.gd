extends Node3D
## Run on a private desktop at real time. No fixed FPS and no screenshots in timed windows.

const TARGET := Vector3(0, 0.1, 3)
var viewport_rid: RID

func _ready() -> void:
	$Camera3D.position = Vector3(0, 1.65, 10)
	$Camera3D.look_at(TARGET + Vector3.UP)
	viewport_rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	await get_tree().create_timer(1.0).timeout
	for id in [6, 0, 2]:
		GameSettings.apply_preset(id, false)
		# Preset changes rebuild the pools asynchronously. A rebuild during the
		# sample resets storm history and contaminates the frame timings.
		await get_tree().process_frame
		while not FxDirector.warm_done():
			await get_tree().process_frame
		seed(4204)
		for kind in FxDirector.pools.pools:
			for particle: GPUParticles3D in FxDirector.pools.pools[kind]:
				particle.use_fixed_seed = true
				particle.seed = 4204
		var label: String = GameSettings.PRESET_NAMES[id]
		print("PROFILE ", label, " size ", get_viewport().get_visible_rect().size, " scale ", get_viewport().scaling_3d_scale)
		# Preload both full and storm-limited effects, then let the window expire.
		for i in 3:
			FxDirector.blast(TARGET)
			await RenderingServer.frame_post_draw
		await get_tree().create_timer(3.0).timeout
		for active in [false, true]:
			if not await _measure(label, active):
				AudioDirector.quit_game(1)
				return
	print("BLAST PERF PASSED")
	AudioDirector.quit_game()

func _measure(label: String, active: bool) -> bool:
	var wall: Array[float] = []
	var gpu: Array[float] = []
	var calls := 0.0
	var spikes := 0
	var emitted := 0
	var count := FxDirector.explosions.blasts
	var skips := FxDirector.explosions.storm_skips
	var start := Time.get_ticks_usec()
	var prev := start
	while prev - start < 6000000:
		# Six groups of three. The third blast exercises the storm limiter.
		if active and emitted < 18 and prev - start >= (emitted / 3) * 1000000 + (emitted % 3) * 120000:
			FxDirector.blast(TARGET + Vector3.RIGHT * ((emitted % 3) - 1) * 1.45)
			emitted += 1
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		wall.append((now - prev) / 1000.0)
		if now - prev > 33333:
			spikes += 1
		prev = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid))
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var blasts := FxDirector.explosions.blasts - count
	var reduced := FxDirector.explosions.storm_skips - skips
	if wall.size() < 60 or blasts != (18 if active else 0) or reduced != (6 if active else 0):
		printerr("Invalid sample ", wall.size(), " blasts ", blasts, " reduced ", reduced)
		return false
	wall.sort()
	gpu.sort()
	var n := wall.size()
	var slowest := maxi(1, ceili(n * 0.01))
	var tail_ms := 0.0
	for i in range(n - slowest, n):
		tail_ms += wall[i]
	print("BLAST ", label, " ", "active" if active else "idle", " ", JSON.stringify({
		"avg_fps": n * 1000000.0 / (prev - start), "low1_fps": slowest * 1000.0 / tail_ms,
		"max_ms": wall.back(), "over_33ms": spikes, "nodes": get_tree().get_node_count(),
		"static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"frames": n, "mean_ms": (prev - start) / 1000.0 / n, "median": wall[n / 2],
		"p99": wall[int(n * 0.99)], "gpu_median": gpu[n / 2], "gpu_p99": gpu[int(n * 0.99)],
		"calls": calls / n, "blasts": blasts, "reduced": reduced}))
	return true
