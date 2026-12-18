extends Node
## AI-2 regression: Endless chunks are rotated, enemies live under a rotated container. The body turn used the LOCAL yaw
## with a WORLD target, so in a 90/180/270 degree chunk every enemy faced sideways or away and never fired (owner GP-1 video).
## Spawns one rifleman under parents rotated 0/90/180/270 deg and checks it faces the player and shoots.
## godot --headless --path . --audio-driver Dummy res://tests/smoke_ai2_rotated.tscn

func _ready() -> void:
	var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	for i in 60:
		await get_tree().physics_frame
	var player := arena.get_node("Player") as Player
	player.global_position = Vector3(-21, 0.1, 15)
	(player.get_node("Damageable") as Damageable).max_health = 100000.0
	(player.get_node("Damageable") as Damageable).reset()
	var fails: Array = []
	for deg in [0.0, 90.0, 180.0, 270.0]:
		var holder := Node3D.new()
		arena.add_child(holder)
		holder.rotation.y = deg_to_rad(deg)
		var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
		holder.add_child(e)
		e.global_position = Vector3(-8, 0, 12)
		e.global_rotation.y = 0.0
		e.brain.notify_hurt(player.global_position, 1.0)   # knows where the player is
		var back := 0
		for i in 360:
			await get_tree().physics_frame
			if i > 90 and e.brain.is_hostile():
				var to := player.global_position - e.global_position
				var f := -e.global_basis.z
				if absf(rad_to_deg(Vector2(f.x, f.z).angle_to(Vector2(to.x, to.z)))) > 30.0:
					back += 1
		var to2 := player.global_position - e.global_position
		var f2 := -e.global_basis.z
		var err := absf(rad_to_deg(Vector2(f2.x, f2.z).angle_to(Vector2(to2.x, to2.z))))
		print("AI2 ROT %3d deg: facing err %.1f, frames off-target %d, shots %d, state %s" % [deg, err, back, e.shots_fired, e.state_name()])
		if err > 20.0 or e.shots_fired == 0:
			fails.append("parent %d deg: err %.1f shots %d" % [deg, err, e.shots_fired])
		holder.queue_free()
		for i in 5:
			await get_tree().physics_frame
	print("SMOKE AI2 ROTATED " + ("PASSED" if fails.is_empty() else "FAIL " + str(fails)))
	get_node("/root/AudioDirector").quit_game(0 if fails.is_empty() else 1)
