extends Node3D
## Run headless for stance drift. For matched frames, use bg.ps1 --resolution 2560x1440
## --fixed-fps 120 res://tests/sw_motion.tscn -- before (or after).

const DT := 1.0 / 120.0
const REPORT := "res://docs/reports/SWARM/motion/"

func _ready() -> void:
	_run.call_deferred()

func _spawn(masked: bool, role := &"rifleman") -> Rifleman:
	var e := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
	e.ai_enabled = false
	e.skin_b = masked
	e.variant = role
	add_child(e)
	e.set_physics_process(false)
	return e

func _pose(e: Rifleman, v: Vector3, turn := 0.0) -> void:
	e.rotation.y += turn * DT
	e.position += e.basis * v * DT
	e.anim.set_locomotion(v, true, DT, turn)
	e.anim.advance(DT)
	e.foot.apply(DT, e.position.y, absf(turn) > 0.5, v.length() > 0.4, true)

func _run() -> void:
	if DisplayServer.get_name() != "headless":
		await _capture()
		return
	for test in [preload("res://tests/test_enemy_anim.gd"), preload("res://tests/test_anim_procedural.gd")]:
		var failed: Array = test.new().run()
		if not failed.is_empty():
			print(failed)
			AudioDirector.quit_game(1)
			return
	var ok := _transitions()
	for masked in [false, true]:
		for v in [Vector3(0, 0, -1.7), Vector3(0, 0, -4.6), Vector3(-2.4, 0, 0), Vector3(2.4, 0, 0),
				Vector3(0, 0, 1.5), Vector3(1.7, 0, -1.7), Vector3.ZERO]:
			var e := _spawn(masked)
			ok = _measure(e, v) and ok
			e.free()
	AudioDirector.quit_game(int(not ok))

func _transitions() -> bool:
	var e := _spawn(false)
	var ok := EnemyAnim.hit_clip(Vector3.RIGHT, &"torso") == &"hit_left" \
			and EnemyAnim.hit_clip(Vector3.LEFT, &"torso") == &"hit_right" \
			and EnemyAnim.hit_clip(Vector3.BACK, &"r_arm") == &"hit_right"
	# A chest-adjacent forearm must use the hitbox's bone even if its impact point is closer to the torso.
	var hit := {"zone": WeaponDef.Zone.BODY, "hit_bone": "mixamorig_LeftForeArm", "point": e.global_position + Vector3.UP, "lethal": true}
	ok = e._hit_reaction(12.0, hit, Vector3.BACK) == &"l_arm" and ok
	var mid := e.anim.set_locomotion(Vector3.ZERO, true, 0.08)
	var frozen := e.anim.set_locomotion(Vector3.ZERO, false, 0.0)
	var lowered := e.anim.set_locomotion(Vector3.FORWARD * 4.6, false, 0.12)
	ok = mid > 0.0 and mid < 1.0 and is_equal_approx(mid, frozen) and is_zero_approx(lowered) and ok
	# One far-LOD update and six near updates represent the same elapsed local time.
	var coarse := EnemyLook.new()
	var fine := EnemyLook.new()
	for rig in [coarse, fine]:
		rig.setup(e.skeleton, e)
		rig.react(&"torso", Vector3.RIGHT, 1.0)
	coarse.step(6.0 * DT)
	for i in 6:
		fine.step(DT)
	ok = coarse.offset(&"torso").y < 0 and coarse.offset(&"torso").distance_to(fine.offset(&"torso")) < 0.0001 and ok
	coarse.step(1.0)
	ok = coarse.offset(&"torso").length() < 0.002 and ok
	e.free()
	print("Motion transitions ", "PASS" if ok else "FAIL")
	return ok

func _measure(e: Rifleman, v: Vector3) -> bool:
	var sk := e.skeleton
	var toes := [sk.find_bone("mixamorig_LeftToeBase"), sk.find_bone("mixamorig_RightToeBase")]
	var prev := [Vector3.ZERO, Vector3.ZERO]
	# The masked rig's toe joint sits about 2 cm higher in its authored stance.
	var threshold := 0.035 if e.skin_b else 0.015
	var distance := 0.0
	var samples := 0
	for tick in 480:
		_pose(e, v, 2.8 if v == Vector3.ZERO else 0.0)
		for i in 2:
			var toe := sk.to_global(sk.get_bone_global_pose(toes[i]).origin)
			if not toe.is_finite():
				return false
			if tick > 120 and toe.y <= threshold and prev[i].y <= threshold:
				distance += Vector2(toe.x - prev[i].x, toe.z - prev[i].z).length()
				samples += 1
			prev[i] = toe
	var mean := distance / (maxi(samples, 1) * DT)
	print("Toe contact ", e.skin_b, " ", v, " n=%d mean=%.3f" % [samples, mean])
	# Diagonals mix two gaits, turning rotates the feet around the body.
	var limit := 1.10 if v == Vector3.ZERO or (v.x != 0 and v.z != 0) else 0.25
	return samples >= 100 and mean <= limit

func _capture() -> void:
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	var pl := arena.get_node("Player") as Player
	pl.camera_rig.yaw = -PI / 2
	pl.camera_rig.pitch = -0.07
	var row := [_spawn(false), _spawn(true), _spawn(true, &"heavy"), _spawn(false, &"flanker")]
	var dirs := [Vector3(0, 0, -1.7), Vector3(0, 0, -4.6), Vector3(-2.4, 0, 0), Vector3(1.7, 0, -1.7)]
	for tick in 177:
		for i in row.size():
			var e: Rifleman = row[i]
			if tick == 0:
				e.rotation.y = [0.6, 2.9, PI / 2, 0.9][i]
				e.position = Vector3(-17, 0.0, 12.3 + i * 1.8) - e.basis * dirs[i] * 1.4
			_pose(e, dirs[i])
			e._aim_w = 1.0
			e._fit_grip(0)
			e._update_gear()
			e.reset_physics_interpolation()
		if tick in [159, 167, 175]:
			await _snap("stride%d" % tick)
	pl.camera_rig.pitch = -0.03
	for d in [10, 25]:
		for i in row.size():
			var e: Rifleman = row[i]
			e.position = Vector3(-21 + d, 0.0, 12.3 + i * 1.8)
			e.rotation.y = PI / 2
			for tick in 90:
				_pose(e, Vector3.ZERO)
			e._aim_w = 1.0
			e._fit_grip(0)
			e._update_gear()
			e.reset_physics_interpolation()
		await _snap("kit%d" % d)
	AudioDirector.quit_game()

func _snap(label: String) -> void:
	for i in 12:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var tag := OS.get_cmdline_user_args()[0]
	assert(tag in ["before", "after"])
	var path := REPORT + tag + "_" + label + ".jpg"
	if img.get_size() != Vector2i(2560, 1440) or img.save_jpg(path, 0.94) != OK:
		AudioDirector.quit_game(1)
		return
	print(path, " ", img.get_size())
