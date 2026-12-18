extends Node
## HOOK-2 headless smoke (run by tools/test.ps1): the lash pull keeps its momentum.
## - standing: the pulled enemy never stalls in front of the player (no hang), reaches the player inside the slow-mo window;
## - strafing aside: it sails past the player's plane and keeps flying behind him (true speed kept after the slow-mo);
## - presentation math: hook never drawn behind the hand, hook grows out of the muzzle, launcher recoil kicks and settles.
const U = preload("res://tests/combat_util.gd")

var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		printerr("  CHECK FAILED: ", msg)

func _ready() -> void:
	_pure()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)
	var player := (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	player.position = Vector3(0, 0.1, 10)
	add_child(player)
	await U.wait(self, 45)
	await _pull(player, false)
	await _pull(player, true)
	await _pull(player, true, 28.0)
	if fails.is_empty():
		print("SMOKE HOOK2 LASH PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		print("SMOKE HOOK2 LASH FAILED ", fails)
		get_node("/root/AudioDirector").quit_game(1)

func _pure() -> void:
	var hand := Vector3(0, 1.5, 0)
	var far := Vector3(0, 1.5, -30)
	for i in 20:
		var tip := LashMotion.cast_tip(hand, far, LashMotion.cast_progress(i * 0.005, LashMotion.cast_time(30.0)))
		_check((tip - hand).dot(far - hand) >= -LashMotion.DIP * 30.0 - 0.001, "hook drawn behind the hand (%s)" % tip)
		_check(tip.z > -0.001 - 30.0 and tip.z < LashMotion.DIP + 0.001, "wind-up dip larger than DIP: %.3f" % tip.z)
	_check(LashMotion.cast_time(30.0) > LashMotion.cast_time(5.0), "far hooks must fly visibly longer")
	_check(LashMotion.hook_scale(0.5) < 0.2 and LashMotion.hook_scale(5.0) >= 1.0, "hook must grow out of the muzzle")
	var Arms := load("res://game/weapons/first_person_arms.gd")
	var peak := 0.0
	for i in 40:
		peak = maxf(peak, Arms.launcher_recoil(i * 0.005))
	_check(Arms.launcher_recoil(0.0) == 0.0 and peak > 0.9, "launcher recoil missing (peak %.2f)" % peak)
	_check(absf(Arms.launcher_recoil(0.5)) < 0.05, "launcher recoil must settle")

func _pull(player: Player, strafe: bool, distance := 12.0) -> void:
	player.global_position = Vector3(0, 0.1, 10)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.lash.cooldown = 0.0
	await U.wait(self, 20)
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	e.ai_enabled = false
	e.position = Vector3(0, 0, 10 - distance)
	add_child(e)
	await U.wait(self, 40)
	U.aim(player, Launch.point_of(e))
	var eye0 := player.camera_rig.camera.global_position
	var fwd := -player.camera_rig.camera.global_basis.z
	_check(player.lash.try_fire(), "lash did not fire")
	var held_min := INF
	var held_ticks := 0
	var passed_at := -1
	var prev := Launch.point_of(e)
	var max_after := 0.0
	var pre_hold := 0.0     # observed (= true, scale 1) speed on the last tick before the slow-mo
	var hold_end := -1
	var after_end := 0.0    # best observed speed in the 0.2 s after the slow-mo ended
	var was_held := false
	for i in 360:
		await get_tree().physics_frame
		if strafe and i == 30:
			Input.action_press("move_right")
		var p := Launch.point_of(e)
		var spd := (p - prev).length() * 120.0
		prev = p
		var held_now: bool = e.is_suspended()
		if not held_now and not was_held and held_ticks == 0:
			pre_hold = spd
		if was_held and not held_now and hold_end < 0:
			hold_end = i
		if hold_end >= 0 and i < hold_end + 24:
			after_end = maxf(after_end, spd)
		was_held = held_now
		if held_now:
			held_ticks += 1
			if held_ticks > 12:   # past the slow-mo ramp
				held_min = minf(held_min, spd)
		if passed_at < 0 and (p - eye0).dot(fwd) < 0.0:
			passed_at = i
		if passed_at >= 0 and i < passed_at + 30:
			max_after = maxf(max_after, spd)
	Input.action_release("move_right")
	var behind := -(Launch.point_of(e) - eye0).dot(fwd)
	print("HOOK2 pre_hold_speed=%.1f after_slowmo_speed=%.1f" % [pre_hold, after_end])
	_check(hold_end >= 0 and absf(after_end - pre_hold) < pre_hold * 0.1, "yank momentum not restored after the slow-mo: %.1f m/s before, %.1f after" % [pre_hold, after_end])
	print("HOOK2 strafe=%s held_ticks=%d held_min_speed=%.2f passed_at=%d max_speed_after=%.1f behind=%.1f" % [strafe, held_ticks, held_min, passed_at, max_after, behind])
	_check(held_ticks > 30, "no visible slow-mo hold (%d ticks)" % held_ticks)
	_check(held_min > 1.0, "pulled enemy frozen in front of the player (%.2f m/s in the slow-mo)" % held_min)
	if strafe:
		_check(passed_at >= 0 and passed_at <= hold_end + 12, "enemy did not pass within 100 ms of release (passed_at %d)" % passed_at)
		_check(max_after > 8.0, "momentum not kept after the slow-mo (%.1f m/s)" % max_after)
		_check(behind > 3.0, "enemy dropped instead of flying on behind the player (%.1f m)" % behind)
	e.queue_free()
	await U.wait(self, 30)
