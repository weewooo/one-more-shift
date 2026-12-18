extends Node3D
## FallGuard smoke (headless, real player): the player stands on a slab, then is dropped past its edge where nothing is below.
## With the down-ray check the guard must put him back on the last safe ground within ~0.7 s (before the old kill plane / 3 s timer).
## godot --headless --path . res://tests/smoke_gp_wld_fallguard.tscn

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(10, 1.0, 10)
	cs.shape = sh
	sb.add_child(cs)
	sb.position = Vector3(0, -0.5, 0)
	add_child(sb)
	var player := (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	if player.has_node("PlayerHealth"):
		player.get_node("PlayerHealth").set("auto_restart", false)
	player.global_position = Vector3(0, 0.2, 0)
	var guard := FallGuard.attach(self, player, -60.0)   # kill plane far below: only the ray check can save him in time
	await _wait(80)
	var ok := player.is_on_floor()
	player.global_position = Vector3(30, 0.5, 0)   # beside the slab, nothing below
	player.velocity = Vector3(0, -6, 0)
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while guard.falls == 0 and frames < 240:
		await get_tree().physics_frame
		frames += 1
	var secs := frames / float(Engine.physics_ticks_per_second)
	var back := player.global_position.x < 12.0
	print("FALLGUARD on_floor=%s respawned=%s after %.2f s, back on slab=%s" % [ok, guard.falls > 0, secs, back])
	if ok and guard.falls == 1 and secs < 0.8 and back:
		print("FALLGUARD PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		printerr("FAIL fall guard did not recover in time")
		get_node("/root/AudioDirector").quit_game(1)
