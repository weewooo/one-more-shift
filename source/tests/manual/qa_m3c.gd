extends Node
## QA-M3c visual capture (non-headless via tools\bg.ps1): res://tests/manual/qa_m3c.tscn
## Saves docs/reports/qa-shots/m3c_<name>.png at the window resolution.
var player: Player
var rig: CameraRig
var arena: Node

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://docs/reports/qa-shots/")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s%s_%s.png" % [dir, _prefix(), nm])
	print("QA SHOT ", nm, " ", img.get_size())

func _aim(p: Vector3) -> void:
	var cam_pos := player.global_position + Vector3(0.0, player.locomotion.eye_height, 0.0)
	var d := (p - cam_pos).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(clampf(d.y, -0.999, 0.999))
	await _wait(2)

func _place(p: Vector3) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _wait(8)

func _ready() -> void:
	# title
	var title: Node = (load("res://game/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(title)
	await _wait(40)
	await _shot("title")
	if title.get("options") != null:
		title.options.open()
		await _wait(20)
		await _shot("settings")
		title.options.visible = false
	title.queue_free()
	await _wait(2)
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate()
	add_child(arena)
	await _wait(120)
	player = arena.get_node("Player") as Player
	rig = player.camera_rig
	await _shot("arena_idle")
	# enemy roles: close look at the nearest enemies
	var es := get_tree().get_nodes_in_group(&"enemy")
	print("QA enemies ", es.size())
	if es.size() > 0:
		var e: Node3D = es[0]
		await _place(e.global_position + Vector3(0, 0.1, 6))
		await _aim(e.global_position + Vector3(0, 1.3, 0))
		await _shot("enemy_close")
	get_tree().call_group(&"enemy", &"queue_free")
	# window glass before + after
	await _place(Vector3(14, 0.1, 7.5))
	await _aim(Vector3(25.5, 2.4, 7.5))
	await _shot("glass_intact")
	Input.action_press("fire")
	await _wait(6)
	Input.action_release("fire")
	await _wait(6)
	var gl := arena.get_node_or_null("GlassWindow")
	print("QA glass ", gl, " broken_after_shot=", gl.broken if gl != null else "n/a")
	await _wait(8)
	await _shot("glass_break")
	await _wait(40)
	await _place(Vector3(23, 0.1, 7.5))
	await _aim(Vector3(35, 1.5, 7.5))
	await _shot("glass_route")
	# hook pull
	await _place(Vector3(3, 0.1, 6))
	await _aim(Vector3(3, 10.7, 0))
	Input.action_press("grapple")
	var n := 0
	while not player.grapple.is_attached() and n < 120:
		await _wait(1)
		n += 1
	await _wait(6)
	await _shot("hook_early")
	await _wait(14)
	await _shot("hook_pull")
	Input.action_release("grapple")
	await _wait(60)
	# rope sag: attach and hold from a distance on flat ground, stop pulling
	await _place(Vector3(-4, 0.1, 14))
	await _aim(Vector3(-4, 9.0, -6))
	Input.action_press("grapple")
	n = 0
	while not player.grapple.is_attached() and n < 120:
		await _wait(1)
		n += 1
	player.grapple.rope_len = 40.0
	await _wait(2)
	await _shot("rope_slack")
	Input.action_release("grapple")
	await _wait(40)
	# barrel kick
	var barrels := get_tree().get_nodes_in_group(&"barrel")
	var b: Node3D = null
	for c in arena.get_children():
		if c is ExplosiveBarrel:
			b = c
			break
	print("QA barrel ", b)
	if b != null:
		await _place(b.global_position + Vector3(0, -0.45, 2.2))
		await _aim(b.global_position)
		await _shot("barrel_pre")
		player.kick.cooldown = 0.0
		player.kick.try_kick()
		var t0 := Time.get_ticks_msec()
		var k := 0
		while is_instance_valid(b) and b.visible and Time.get_ticks_msec() - t0 < 8000:
			await _wait(8)
			if k < 3:
				await _shot("barrel_kick%d" % k)
			k += 1
		print("QA barrel exploded after frames ", k * 8, " ms ", Time.get_ticks_msec() - t0)
		for i in 3:
			await _wait(4)
			await _shot("explosion%d" % i)
	await _wait(20)
	await _shot("barrel_after")
	# death summary
	player.health.auto_restart = false
	player.health.damageable.take_damage(9999.0, {"source": "enemy"})
	print("QA hp ", player.health.damageable.health)
	await get_tree().create_timer(4.0, true, false, true).timeout
	await _wait(5)
	await _shot("death_summary")
	get_tree().quit()

func _prefix() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--prefix="):
			return a.get_slice("=", 1)
	return "m3c"
