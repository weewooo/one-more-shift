extends Node
## GUI capture + perf driver for game/fx (not headless, silent via run.ps1):
##   tools\run.ps1 res://tests/manual/fx_shots.tscn -- --fx-preset=ultra --fx-mode=shots --fx-tag=after
##   tools\run.ps1 res://tests/manual/fx_shots.tscn -- --fx-preset=low   --fx-mode=perf
## shots: PNGs to docs/reports/qa-shots/fx_<tag>_<name>.png.  perf: prints frame statistics for the arena with a
## stream of explosions, impacts and muzzle flashes.

var player: Player
var rig: CameraRig
var tag := "after"
var mode := "shots"
var arena: Node

func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.get_slice("=", 1)
	return def

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://docs/reports/qa-shots/")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png("%sfx_%s_%s.png" % [dir, tag, name])
	print("FX SHOT ", name, " ", img.get_size())

func _aim(p: Vector3) -> void:
	var cam_pos := player.global_position + Vector3(0.0, player.locomotion.eye_height, 0.0)
	var d := (p - cam_pos).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(clampf(d.y, -0.999, 0.999))
	await _wait(2)

func _ready() -> void:
	tag = _arg("--fx-tag", "after")
	mode = _arg("--fx-mode", "shots")
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate()
	add_child(arena)
	await _wait(90)
	player = arena.get_node("Player") as Player
	rig = player.camera_rig
	if mode == "perf":
		await _perf()
	else:
		await _shots()
	get_tree().quit()

func _shots() -> void:
	await _shot("arena")
	get_tree().call_group(&"enemy", &"queue_free")
	player.global_position = Vector3(0, 0.1, 10)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _wait(20)
	await _aim(Vector3(0, 1.5, -20))
	await _shot("hall_shafts")
	# impacts on the far wall + muzzle flash
	for i in 6:
		Events.shot_fired.emit(load("res://game/data/weapons/pump.tres"))
		await _wait(1)
	await _shot("muzzle")
	# explosion 9 m ahead
	var fwd := -player.camera_rig.camera.global_basis.z
	var pos := player.global_position + fwd * 9.0
	pos.y = 0.1
	get_tree().call_group(&"hanging_fixtures", &"blast", pos)
	await _wait(10)
	await _shot("explosion_early")
	await _wait(30)
	await _shot("explosion_smoke")
	await _wait(150)
	await _shot("scorch")
	Events.player_damaged.emit(30.0, {})
	await _wait(2)
	await _shot("hit_aberration")
	Events.health_changed.emit(14.0, 100.0)
	await _wait(60)
	await _shot("low_hp")
	Events.health_changed.emit(100.0, 100.0)
	await _wait(40)
	await _aim(player.global_position + Vector3(0, 1.7, 0) + Vector3(0, -0.2, -6))
	await _shot("crosshair")

func _perf() -> void:
	var seconds := float(_arg("--fx-seconds", "20"))
	var times: Array[float] = []
	var t_end := Time.get_ticks_msec() + seconds * 1000.0
	var last := Time.get_ticks_usec()
	var next_blast := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var holder := player.weapon_holder
	while Time.get_ticks_msec() < t_end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		next_blast -= times.back() / 1000.0
		if next_blast <= 0.0:
			next_blast = 0.4
			for k in 3:   # three simultaneous blasts, exceeds the pool on purpose
				var p := player.global_position + Vector3(rng.randf_range(-8, 8), 0.1, rng.randf_range(-14, -4))
				get_tree().call_group(&"hanging_fixtures", &"blast", p)
		if Engine.get_process_frames() % 6 == 0:
			Events.shot_fired.emit(holder.defs[0])
	times = times.slice(60)   # warm-up
	times.sort()
	var sum := 0.0
	for t in times:
		sum += t
	var avg := sum / times.size()
	var low1 := times.slice(int(times.size() * 0.99))
	var l1 := 0.0
	for t in low1:
		l1 += t
	l1 /= maxf(low1.size(), 1)
	print("FX PERF preset=%s frames=%d avg_ms=%.3f avg_fps=%.0f p99_ms=%.3f 1pct_low_fps=%.0f max_ms=%.2f res=%s fx=%s" % [
		_arg("--fx-preset", "high"), times.size(), avg, 1000.0 / avg, times[int(times.size() * 0.99)], 1000.0 / l1, times.back(),
		get_viewport().get_visible_rect().size, str(get_node("/root/FxDirector").stats())])
