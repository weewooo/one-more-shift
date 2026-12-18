extends Node
## GP-AI (headless): an enemy that sees the player turns to face him within a few seconds and fires rounds that point
## at him; the head bone stays above neck and chest in every state. godot --headless --path . res://tests/smoke_gp_ai.tscn

var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		printerr("FAIL " + msg)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _bone_y(e: Rifleman, nm: String) -> float:
	var sk := e.skeleton
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_" + nm))).origin.y

func _head_ok(e: Rifleman, tag: String, rest_len: float) -> void:
	var h := _bone_y(e, "Head")
	var n := _bone_y(e, "Neck")
	var c := _bone_y(e, "Spine2")
	var top := _bone_y(e, "HeadTop_End")
	_check(top > h + 0.12 and h > n + 0.01 and n > c + 0.05, "%s: head-top %.2f head %.2f neck %.2f chest %.2f not stacked upward" % [tag, top, h, n, c])
	_check(e.head_lean_deg <= e.config.head_max_lean_deg + 8.0, "%s: head leans %.0f deg" % [tag, e.head_lean_deg])
	var sk := e.skeleton
	var d := ((sk.get_bone_global_pose(sk.find_bone("mixamorig_Head")).origin - sk.get_bone_global_pose(sk.find_bone("mixamorig_Neck")).origin)).length()
	_check(absf(d - rest_len) < 0.02, "%s: head-neck distance %.3f vs rest %.3f" % [tag, d, rest_len])

func _ready() -> void:
	var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await _wait(60)
	var player := arena.get_node("Player") as Player
	player.global_position = Vector3(-21, 0.1, 15)
	var pd := player.get_node("Damageable") as Damageable
	pd.max_health = 100000.0
	pd.reset()
	for variant in [&"rifleman", &"shotgunner", &"flanker", &"heavy", &"marksman"]:
		for yaw_off in [0.0, 90.0, 180.0, -90.0]:
			var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
			e.variant = variant
			arena.add_child(e)
			e.global_position = Vector3(-6, 0, 15)
			var face := PI * 0.5   # looking -X, straight at the player
			e.rotation.y = face + deg_to_rad(yaw_off)
			var sk := e.skeleton
			var rest_len := (sk.get_bone_global_rest(sk.find_bone("mixamorig_Head")).origin - sk.get_bone_global_rest(sk.find_bone("mixamorig_Neck")).origin).length()
			var tag := "%s/%+.0f" % [variant, yaw_off]
			var errs: Array = []
			var cnt := [0]
			e.shot.connect(func(en: Rifleman, _from: Vector3, to: Vector3):
				cnt[0] += 1
				var want: Vector3 = player.global_position + Vector3(0, 1.3, 0) - en.muzzle()
				var got: Vector3 = to - en.muzzle()
				errs.append(rad_to_deg(want.angle_to(got))))
			# a hit to wake the enemy when it starts facing away (it must then turn to the attacker)
			var face_t := -1.0
			for i in 60 * 14:
				await get_tree().physics_frame
				if i == 5 and absf(yaw_off) > 100.0:
					e.brain.notify_hurt(player.global_position, 1.0)
				if face_t < 0.0 and i > 5:
					var f := -e.global_basis.z
					var to_p := player.global_position - e.global_position
					if rad_to_deg(Vector2(f.x, f.z).angle_to(Vector2(to_p.x, to_p.z))) < 15.0 and e.brain.is_hostile():
						face_t = i / 60.0
				if i == 300 or i == 600:
					_head_ok(e, tag + " t%d" % i, rest_len)
			_check(face_t >= 0.0 and face_t < 4.0, "%s: faced the player after %.1fs (state %s)" % [tag, face_t, e.state_name()])
			_check(cnt[0] >= (2 if variant in [&"rifleman", &"heavy"] else 1), "%s: only %d shots in 14s (state %s)" % [tag, cnt[0], e.state_name()])
			var worst := 0.0
			for v in errs:
				worst = maxf(worst, v)
			# shot rays leave the muzzle within the spread cone (marksman/warning round excluded via generous tolerance)
			var big := 0
			for v in errs:
				if v > 12.0:
					big += 1
			_check(big <= 1, "%s: %d/%d shots pointed >12 deg off the player (max %.1f)" % [tag, big, errs.size(), worst])
			print("GPAI %s shots %d face %.1fs worst %.1f state %s" % [tag, cnt[0], face_t, worst, e.state_name()])
			e.queue_free()
			await _wait(5)
	print("GP-AI SMOKE " + ("FAILED" if not fails.is_empty() else "PASSED"))
	get_node("/root/AudioDirector").quit_game(1 if not fails.is_empty() else 0)
