extends Node
## Rope grapple integration smoke (headless, real physics, the real test room): attach, miss, range, refire, pendulum,
## release keeps speed, obstruction, lost/moved anchor, spam, wallrun/slide interrupt, shooting while roped.
## godot --headless --path . res://tests/smoke_grapple.tscn   (run by tools/test.ps1)

var fails: Array = []
var player: Player
var loco: Locomotion
var rig: CameraRig
var gr: Grapple
var t: MovementTuning
var _reasons: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		printerr("  CHECK FAILED: ", msg)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _until(cond: Callable, max_ticks: int) -> int:
	for i in max_ticks:
		if cond.call():
			return i
		await get_tree().physics_frame
	return -1

func _hs() -> float:
	return MovementMath.hspeed(player.velocity)

func _release_all() -> void:
	for a in ["move_forward", "sprint", "crouch", "jump", "move_left", "move_right", "grapple", "fire"]:
		Input.action_release(a)

func _place(pos: Vector3, vel := Vector3.ZERO, settle := 10) -> void:
	_release_all()
	await _wait(3)
	player.global_position = pos
	player.velocity = vel
	player.reset_physics_interpolation()
	await _wait(settle)

func _aim_at(p: Vector3) -> void:
	var cam_pos := player.global_position + Vector3(0.0, loco.eye_height, 0.0)
	var d := (p - cam_pos).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(clampf(d.y, -0.999, 0.999))
	await get_tree().process_frame
	await get_tree().process_frame

func _ready() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(30)
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = main.get_node("Player") as Player
	loco = player.locomotion
	rig = player.camera_rig
	gr = player.grapple
	t = loco.tuning
	gr.released.connect(func(r: StringName) -> void: _reasons.append(r))
	await _test_attach_and_release(main)
	await _test_miss_and_refire()
	await _test_range()
	await _test_pendulum()
	await _test_reel()
	await _test_obstruction(main)
	await _test_lost_and_moved(main)
	await _test_interrupts()
	await _test_shoot_while_roped()
	await _test_spam()
	_release_all()
	if fails.is_empty():
		print("GRAPPLE SMOKE PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("GRAPPLE SMOKE FAIL ", m)
		get_node("/root/AudioDirector").quit_game(1)

func _fire_at(target: Vector3) -> void:
	await _aim_at(target)
	Input.action_press("grapple")

func _test_attach_and_release(_main: Node) -> void:
	print("-- attach / release")
	await _place(Vector3(3, 0.1, 6))
	await _fire_at(Vector3(3, 10.7, 0))
	await _wait(3)
	_check(gr.phase == Grapple.Phase.FLYING, "hook must travel (not instant): phase %d after 3 ticks" % gr.phase)
	var n := await _until(func() -> bool: return gr.phase == Grapple.Phase.ATTACHED, 120)
	_check(n >= 2, "hook attached too fast (%d ticks): must be visible in flight" % n)
	_check(n >= 0, "hook never attached to the beam")
	_check(gr.anchor.y > 10.2 and gr.anchor.y < 10.5, "anchor not on the beam underside: %s" % str(gr.anchor))
	_check(player.global_position.distance_to(gr.anchor) < t.grapple_range, "anchor beyond range")
	await _wait(30)
	_check(gr.is_attached(), "rope must stay attached while the button is held")
	_check(player.global_position.y > 1.0, "reel did not lift the player (y %.2f)" % player.global_position.y)
	# release keeps full velocity
	var before := player.velocity
	Input.action_release("grapple")
	await _wait(2)
	_check(not gr.is_attached(), "release did not detach")
	var after := player.velocity
	_check(after.length() > before.length() * 0.9, "release lost speed %.2f -> %.2f" % [before.length(), after.length()])
	await _wait(20)

func _test_miss_and_refire() -> void:
	print("-- miss / refire")
	await _place(Vector3(0, 0.1, 10))
	await _fire_at(player.global_position + Vector3(0, 100, 0.001))
	var attached := false
	var ended := false
	for i in 120:
		await get_tree().physics_frame
		attached = attached or gr.phase == Grapple.Phase.ATTACHED
		if gr.phase == Grapple.Phase.RETRACT or gr.phase == Grapple.Phase.IDLE:
			ended = true
			break
	_check(ended and not attached, "straight-up shot must miss and retract (ended %s, attached %s)" % [ended, attached])
	# refire at once, no cooldown
	Input.action_release("grapple")
	await _wait(1)
	await _aim_at(Vector3(3, 10.7, 0))
	Input.action_press("grapple")
	await _wait(2)
	_check(gr.phase == Grapple.Phase.FLYING or gr.phase == Grapple.Phase.ATTACHED, "refire right after a miss was refused (phase %d)" % gr.phase)
	Input.action_release("grapple")
	await _wait(30)

func _test_range() -> void:
	print("-- range")
	# 38 m to the north wall: attaches
	await _place(Vector3(0, 0.1, 18))
	await _fire_at(Vector3(0, 1.65, -30))
	var n := await _until(func() -> bool: return gr.phase == Grapple.Phase.ATTACHED, 120)
	_check(n >= 0 and gr.anchor.z < -19.0, "38 m shot should attach to the north wall (anchor %s)" % str(gr.anchor))
	Input.action_release("grapple")
	await _wait(30)
	# range limited to 20 m: the 38 m wall is out of range, never attaches
	var range0 := t.grapple_range
	t.grapple_range = 20.0
	await _place(Vector3(0, 0.1, 18))
	await _fire_at(Vector3(0, 1.65, -30))
	var attached := false
	for i in 120:
		await get_tree().physics_frame
		attached = attached or gr.phase == Grapple.Phase.ATTACHED
	_check(not attached, "attached beyond max range")
	t.grapple_range = range0
	Input.action_release("grapple")
	await _wait(10)
	# no_grapple group excluded
	var nog := StaticBody3D.new()
	nog.add_to_group("no_grapple")
	nog.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(6, 6, 0.5)
	cs.shape = bs
	nog.add_child(cs)
	nog.position = Vector3(-14, 3, 2)
	add_child(nog)
	await _place(Vector3(-14, 0.1, 9))
	await _fire_at(Vector3(-14, 2, 2))
	attached = false
	for i in 60:
		await get_tree().physics_frame
		attached = attached or gr.phase == Grapple.Phase.ATTACHED
	_check(not attached, "no_grapple surface must not accept the hook")
	Input.action_release("grapple")
	nog.queue_free()
	await _wait(20)

func _test_pendulum() -> void:
	print("-- pendulum (reel off)")
	var a := t.reel_accel
	var l := t.reel_len_rate
	var m := t.reel_ang_momentum
	t.reel_accel = 0.0
	t.reel_len_rate = 0.0
	t.reel_ang_momentum = 0.0
	await _place(Vector3(7, 6.5, 0), Vector3.ZERO, 1)
	await _fire_at(Vector3(3, 10.7, 0))
	var n := await _until(func() -> bool: return gr.phase == Grapple.Phase.ATTACHED, 60)
	_check(n >= 0, "pendulum: no attach")
	rig.yaw = 0.0   # face -Z so the swing along X is sideways motion (roll needs lateral speed)
	var len0 := gr.rope_len
	var min_vx := 0.0
	var max_vx := 0.0
	var max_d := 0.0
	var max_roll := 0.0
	var finite := true
	for i in 480:
		await get_tree().physics_frame
		if not gr.is_attached():
			print("   pendulum ended at tick %d reasons %s pos %s vel %s" % [i, str(_reasons), str(player.global_position), str(player.velocity)])
			break
		var v := player.velocity
		finite = finite and is_finite(v.x) and is_finite(v.y) and is_finite(v.z)
		min_vx = minf(min_vx, v.x)
		max_vx = maxf(max_vx, v.x)
		max_roll = maxf(max_roll, absf(loco.roll_target))
		max_d = maxf(max_d, gr.body_center(player).distance_to(gr.anchor))
	_check(finite, "pendulum: NaN velocity")
	_check(min_vx < -3.0 and max_vx > 1.0, "pendulum: horizontal velocity did not reverse under the anchor (vx %.2f .. %.2f)" % [min_vx, max_vx])
	_check(max_d < len0 + 0.35, "pendulum: rope stretched to %.2f (length %.2f)" % [max_d, len0])
	_check(max_roll > 0.005, "pendulum: no camera roll into the swing")
	# release mid-swing keeps horizontal speed
	var hs := _hs()
	Input.action_release("grapple")
	await _wait(1)
	_check(_hs() > hs * 0.93, "release mid-swing lost horizontal speed %.2f -> %.2f" % [hs, _hs()])
	t.reel_accel = a
	t.reel_len_rate = l
	t.reel_ang_momentum = m
	await _wait(30)

func _test_reel() -> void:
	print("-- reel")
	await _place(Vector3(3, 0.1, 8))
	await _fire_at(Vector3(3, 10.7, 0))
	await _until(func() -> bool: return gr.phase == Grapple.Phase.ATTACHED, 60)
	var d0 := gr.body_center(player).distance_to(gr.anchor)
	await _wait(60)
	var d1 := gr.body_center(player).distance_to(gr.anchor)
	_check(d1 < d0 - 2.0, "reel did not shorten the rope %.2f -> %.2f" % [d0, d1])
	_check(gr.rope_len >= t.rope_min_length - 0.01, "rope shorter than minimum")
	_check(_hs() < 40.0 and player.velocity.length() < 60.0, "reel speed ran away %.1f" % player.velocity.length())
	# jump off = detach with upward boost in the air
	await _until(func() -> bool: return not player.is_on_floor(), 60)
	var vy := player.velocity.y
	Input.action_press("jump")
	await _wait(2)
	Input.action_release("jump")
	_check(not gr.is_attached(), "jump did not detach")
	_check(player.velocity.y > vy + 2.0, "jump off the rope gave no upward boost (%.2f -> %.2f)" % [vy, player.velocity.y])
	Input.action_release("grapple")
	await _wait(60)

func _test_obstruction(main: Node) -> void:
	print("-- obstruction")
	await _place(Vector3(3, 0.1, 6))
	await _fire_at(Vector3(3, 10.7, 0))
	await _until(func() -> bool: return gr.phase == Grapple.Phase.ATTACHED, 60)
	_reasons.clear()
	var slab := StaticBody3D.new()
	slab.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(8, 0.4, 8)
	cs.shape = bs
	slab.add_child(cs)
	slab.position = Vector3(3, 5.0, 3)
	main.add_child(slab)
	var n := await _until(func() -> bool: return not gr.is_attached(), 60)
	_check(n >= 0, "blocked rope did not detach")
	_check(n < 40, "blocked rope detached too late (%d ticks)" % n)
	_check(_reasons.has(&"obstructed"), "detach reason should be obstructed: %s" % str(_reasons))
	slab.queue_free()
	Input.action_release("grapple")
	await _wait(30)

func _test_lost_and_moved(main: Node) -> void:
	print("-- anchor lost / moved")
	var box := StaticBody3D.new()
	box.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2, 2, 2)
	cs.shape = bs
	box.add_child(cs)
	box.position = Vector3(-14, 3, 0)
	main.add_child(box)
	for mode in ["lost", "moved"]:
		await _place(Vector3(-14, 0.1, 8))
		await _fire_at(Vector3(-14, 3, 0))
		var n := await _until(func() -> bool: return gr.phase == Grapple.Phase.ATTACHED, 60)
		_check(n >= 0, "anchor box not attached (%s)" % mode)
		_reasons.clear()
		if mode == "lost":
			box.free()
		else:
			box.position += Vector3(0, 0, 1.0)
		await _wait(3)
		_check(not gr.is_attached(), "anchor %s: rope should let go" % mode)
		_check(_reasons.has(StringName(mode)), "anchor %s: wrong reason %s" % [mode, str(_reasons)])
		Input.action_release("grapple")
		await _wait(10)
		if mode == "lost":
			box = StaticBody3D.new()
			box.collision_layer = 1
			var cs2 := CollisionShape3D.new()
			cs2.shape = bs
			box.add_child(cs2)
			box.position = Vector3(-14, 3, 0)
			main.add_child(box)
	box.queue_free()

func _test_interrupts() -> void:
	print("-- wallrun / slide interrupt")
	# wallrun beside RunWall (x=-6, east face -5.75) then grapple the pillar
	await _place(Vector3(-5.2, 3.2, 10.8), Vector3(0, 0.0, -6.5), 1)
	Input.action_press("move_forward")
	var up := await _until(func() -> bool: return loco.state == Locomotion.State.WALLRUN, 40)
	_check(up >= 0, "interrupt: wallrun did not start")
	await _fire_at(Vector3(-3, 5, 0))
	var n := await _until(func() -> bool: return gr.phase == Grapple.Phase.ATTACHED, 60)
	_check(n >= 0, "interrupt: no attach from a wallrun")
	await _wait(2)
	_check(not loco.is_wallrunning(), "attaching must end the wallrun")
	Input.action_release("grapple")
	_release_all()
	await _wait(80)
	# slide
	await _place(Vector3(0, 0.1, 18))
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _wait(40)
	Input.action_press("crouch")
	await _wait(12)
	_check(loco.is_sliding(), "interrupt: slide did not start")
	await _fire_at(Vector3(3, 10.7, 0))
	var att := await _until(func() -> bool: return gr.phase == Grapple.Phase.ATTACHED, 120)
	_check(att >= 0, "interrupt: no attach from a slide")
	await _until(func() -> bool: return not loco.is_sliding(), 30)
	_check(not loco.is_sliding(), "attaching must end the slide")
	_release_all()
	await _wait(60)

func _test_shoot_while_roped() -> void:
	print("-- shoot while roped")
	await _place(Vector3(3, 0.1, 8))
	await _fire_at(Vector3(3, 10.7, 0))
	await _until(func() -> bool: return gr.phase == Grapple.Phase.ATTACHED, 60)
	var shots := player.weapon_holder.shots_fired
	var ev := InputEventAction.new()
	ev.action = "fire"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(6)
	ev = InputEventAction.new()
	ev.action = "fire"
	ev.pressed = false
	Input.parse_input_event(ev)
	_check(gr.is_attached(), "firing a weapon must not drop the rope")
	_check(player.weapon_holder.shots_fired > shots, "could not shoot while roped")
	Input.action_release("grapple")
	await _wait(60)

func _test_spam() -> void:
	print("-- spam")
	await _place(Vector3(3, 0.1, 6))
	var targets := [Vector3(3, 10.7, 0), Vector3(-12, 6.2, -17), Vector3(-18, 9.0, -3), Vector3(3, 60, 0), Vector3(15, 3, -2)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var prev := player.global_position
	var worst := 0.0
	var bad := false
	Input.action_press("move_forward")
	for k in 60:
		await _aim_at(targets[rng.randi() % targets.size()])
		Input.action_press("grapple")
		for i in rng.randi_range(1, 9):
			await get_tree().physics_frame
			worst = maxf(worst, player.global_position.distance_to(prev))
			prev = player.global_position
			bad = bad or not is_finite(player.global_position.x + player.global_position.y + player.global_position.z) or not is_finite(player.velocity.length())
		Input.action_release("grapple")
		if rng.randf() < 0.5:
			Input.action_press("jump")
		for i in rng.randi_range(0, 4):
			await get_tree().physics_frame
			worst = maxf(worst, player.global_position.distance_to(prev))
			prev = player.global_position
		Input.action_release("jump")
		if player.global_position.y < -5.0 or absf(player.global_position.x) > 21.0 or absf(player.global_position.z) > 21.0:
			await _place(Vector3(3, 0.1, 6))
			prev = player.global_position
	_release_all()
	await _wait(60)
	_check(not bad, "spam: NaN position/velocity")
	_check(worst < 1.2, "spam: teleport-like step of %.2f m in one tick" % worst)
	_check(player.velocity.length() < 80.0, "spam: speed ran away %.1f" % player.velocity.length())
