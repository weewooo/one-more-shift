extends Node
## Private QA export only. See tools/benchmark-oms.ps1 for the paired sequence.
## Combat uses the real input bot and caps replenishment at authored spawn markers.
## The player is healed between hits to prevent death menus from replacing the load.
const MODES := ["empty", "combat", "dense", "particles", "traversal", "streaming", "endless", "arena"]
const SIZE := Vector2i(1280, 720)
var mode := ""
var seconds := 0
var preset := -1
var started := -1
var logger: PerfLog
var arena: EnemyArena
var player: Player
var bot: TestBot
var streamer: ChunkStreamer
var loads := 0
var capacity := 0
var peak := 0
var blasts := 0
var next_fill := 0
var next_blast := 0
var refills := 0
var repairs := 0
var failures: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var profile := OS.get_environment("APPDATA").replace("\\", "/")
	if not OS.is_debug_build() or OS.has_feature("editor") or DisplayServer.get_name() == "headless" \
			or AudioServer.get_driver_name() != "Dummy" or OS.get_environment("FPS_NO_MOUSE_LOCK") != "1" \
			or not profile.get_file().begins_with("oms-bench-") or not OS.get_user_data_dir().replace("\\", "/").begins_with(profile + "/"):
		get_tree().quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bench-scene="): mode = arg.get_slice("=", 1)
		if arg.begins_with("--bench-seconds="): seconds = int(arg.get_slice("=", 1))
		if arg.begins_with("--bench-preset="): preset = GameSettings.PRESET_NAMES.find(arg.get_slice("=", 1))
	for node in FxDirector.get_children():
		if node is PerfLog:
			logger = node
	if not mode in MODES or not preset in [0, 2, 6] or seconds < 15 or logger == null:
		get_tree().quit(2)
		return
	GameSettings.set_value(&"window_mode", 0, false)
	GameSettings.set_value(&"resolution", SIZE, false)
	GameSettings.set_value(&"fps_cap", 0, false)
	GameSettings.set_value(&"vsync", false, false)
	GameSettings.apply_preset(preset, false)
	await get_tree().create_timer(1.0).timeout
	seed(42)
	if mode in ["traversal", "streaming", "endless"]:
		var world := preload("res://game/world/gen/endless_rooms.tscn").instantiate()
		world.set("enemies", mode != "traversal")
		world.set("seed_override", 42)
		world.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(world)
		streamer = world.get("streamer") as ChunkStreamer
		streamer.chunk_loaded.connect(func(_idx: int) -> void: loads += 1)
	else:
		if mode == "arena":
			ArenaRun.begin(get_tree(), 42)
		arena = preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
		arena.spawn_on_start = mode == "arena"
		arena.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(arena)
		capacity = 4 if mode == "combat" else (8 if mode == "dense" else 0)
	player = get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		get_tree().quit(2)
		return
	player.health.auto_restart = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	if mode in ["empty", "particles"]:
		for slots in FxDirector.pools.pools.values():
			for particle: GPUParticles3D in slots:
				particle.use_fixed_seed = true
				particle.seed = 4204
	else:
		MouseLock.capture()
		bot = TestBot.new()
		bot.duration = seconds + 60.0
		bot.autoquit = false
		add_child(bot)
	if capacity > 0:
		_fill()
	logger.begin_window()
	started = Time.get_ticks_msec()

func _fill() -> void:
	var positions: Array[Vector3] = [player.global_position]
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy is Rifleman and not enemy.is_dead():
			positions.append(enemy.global_position)
	for spot in get_tree().get_nodes_in_group(&"enemy_spawn"):
		if positions.size() > capacity:
			break
		var point := (spot as Node3D).global_position
		var free_spot := true
		for other in positions:
			if other.distance_squared_to(point) < 6.25:
				free_spot = false
				break
		if free_spot:
			arena.spawn_at(spot as Node3D, positions.size() % 2 == 0)
			positions.append(point)
	peak = maxi(peak, positions.size() - 1)

func _process(_delta: float) -> void:
	if started < 0:
		return
	var elapsed := Time.get_ticks_msec() - started
	if not is_instance_valid(player) or not player.health.damageable.alive:
		failures.append("Player lost before sample ended")
		_finish(elapsed)
		return
	if elapsed >= seconds * 1000:
		_finish(elapsed)
		return
	if elapsed >= next_fill:
		next_fill = elapsed + 250
		if capacity > 0:
			_fill()
		var hp := player.health.damageable
		if hp.health < hp.max_health:
			player.health.restore(hp.max_health - hp.health)
			repairs += 1
		if bot != null and player.weapon_holder.total_ammo() == 0:
			player.weapon_holder.add_ammo(60, false)
			refills += 1
	if mode == "particles" and elapsed >= next_blast:
		FxDirector.blast(Vector3(-15, 0.1, 15) + Vector3.FORWARD * float(blasts % 3 - 1))
		blasts += 1
		next_blast += 150
	if mode == "arena" and arena.rogue.state == ArenaRun.State.PICK and not arena.rogue._offered.is_empty():
		arena.rogue._picker.call("_pick", arena.rogue._offered[0])

func _finish(elapsed: int) -> void:
	started = -1
	logger.set_process(false)
	logger.write()
	var result := {
		"scenario": mode, "seconds": seconds, "elapsed_ms": elapsed, "seed": 42,
		"preset": GameSettings.PRESET_NAMES[preset], "size": str(get_viewport().get_visible_rect().size),
		"render_scale": get_viewport().scaling_3d_scale, "fps_limit": Engine.max_fps,
		"vsync": DisplayServer.window_get_vsync_mode(), "gpu": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(), "cpu": OS.get_processor_name(),
		"peak_living": peak, "target_living": capacity, "blasts": blasts,
		"player_heals": repairs, "ammo_refills": refills, "loads": loads,
	}
	if Vector2i(get_viewport().get_visible_rect().size) != SIZE or Engine.max_fps != 0 or result.vsync != DisplayServer.VSYNC_DISABLED:
		failures.append("Display settings differ from requested uncapped 720p")
	if bot != null:
		result.merge({"shots": bot.shots, "kills": bot.kills, "meters": bot.distance,
			"chunks": bot.chunks_seen.size(), "falls": bot.falls, "slides": bot.slides,
			"hooks": bot.hooks, "wallruns": bot.wallruns, "stuck_seconds": bot.stuck_total})
		if bot.errors.size() > 0 or bot.stuck_total > seconds * 0.3:
			failures.append("Invalid bot movement or input")
	if capacity > 0 and (peak < capacity or bot.shots < 1):
		failures.append("Combat workload not reached")
	if mode == "particles" and blasts < 6 * seconds:
		failures.append("Particle workload not reached")
	if mode == "traversal" and (bot.distance < seconds * 3.0 or bot.slides + bot.hooks + bot.wallruns < 1):
		failures.append("Rapid traversal not reached")
	if streamer != null:
		result.merge({"max_stream_ms": streamer.max_step_ms, "max_finalize_ms": streamer.max_finalize_ms})
		if loads == 0 or bot.chunks_seen.size() < 2:
			failures.append("No chunk streaming")
	if mode == "arena":
		result.wave = arena.rogue.wave
		if arena.rogue.wave < 2 or bot.shots == 0:
			failures.append("No wave progress")
	result.failures = failures
	var file := FileAccess.open("user://perf/scenario.json", FileAccess.WRITE)
	if file == null:
		failures.append("Cannot write benchmark metadata")
	else:
		file.store_string(JSON.stringify(result))
		file.close()
	print("BENCH ", mode, " ", "PASS" if failures.is_empty() else str(failures))
	AudioDirector.quit_game(int(not failures.is_empty()))
