extends Node
## Movement integration smoke (headless, real physics, the real test room): slide, double jump, wallrun, walljump,
## mantle/vault, toggle-crouch slide, and the full chain. godot --headless --path . res://tests/smoke_movement.tscn
## Not auto-discovered by run_tests.gd (name does not start with test_); tools/test.ps1 runs it.

var fails: Array = []
var player: Player
var loco: Locomotion
var rig: CameraRig
var t: MovementTuning

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)
		printerr("  CHECK FAILED: ", msg)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _hs() -> float:
	return MovementMath.hspeed(player.velocity)

func _place(pos: Vector3, yaw := 0.0, vel := Vector3.ZERO, settle := 18) -> void:
	for a in ["move_forward", "move_back", "sprint", "crouch", "jump", "move_left", "move_right"]:
		Input.action_release(a)
	player.global_position = pos
	player.velocity = vel
	rig.yaw = yaw
	player.reset_physics_interpolation()
	await _wait(settle)

func _tap(action: String, ticks := 2) -> void:
	Input.action_press(action)
	await _wait(ticks)
	Input.action_release(action)

## Wait until cond is true; returns ticks waited or -1 on timeout.
func _until(cond: Callable, max_ticks: int) -> int:
	for i in max_ticks:
		if cond.call():
			return i
		await get_tree().physics_frame
	return -1

func _ready() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(30)
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = main.get_node("Player") as Player
	loco = player.locomotion
	rig = player.camera_rig
	t = loco.tuning
	await _test_slide()
	await _test_slide_hop()
	await _test_double_jump()
	await _test_wallrun()
	await _test_mantle()
	await _test_toggle_crouch_slide()
	await _test_chain()
	await _test_omni()
	await _scripted_chain()
	if fails.is_empty():
		print("MOVEMENT SMOKE PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("MOVEMENT SMOKE FAIL ", m)
		get_node("/root/AudioDirector").quit_game(1)

func _sprint_forward(ticks: int) -> void:
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _wait(ticks)

func _test_omni() -> void:
	GameSettings.set_value(&"crouch_toggle", false, false)
	for direction in ["move_back", "move_left", "move_right"]:
		await _place(Vector3(0, 0.1, 10))
		Input.action_press(direction)
		Input.action_press("sprint")
		await _wait(35)
		_check(loco.state == Locomotion.State.SPRINT and _hs() > t.sprint_speed - 0.5, direction + " sprint")
		Input.action_press("crouch")
		await _wait(4)
		_check(loco.is_sliding(), direction + " slide")
	await _place(Vector3(0, 0.1, 10))
	Input.action_press("move_back")
	Input.action_press("move_right")
	Input.action_press("sprint")
	await _wait(35)
	_check(player.is_on_floor() and player.velocity.x > 7 and player.velocity.z > 7, "diagonal ground sprint")
	Input.action_press("jump")
	await _wait(3)
	_check(player.velocity.y > 0 and loco.state == Locomotion.State.AIR, "jump from diagonal sprint")

func _test_slide() -> void:
	print("-- slide")
	await _place(Vector3(0, 0.1, 18))
	await _sprint_forward(40)
	var pre := _hs()
	_check(pre > t.sprint_speed - 0.5, "sprint speed before slide %.2f" % pre)
	Input.action_press("crouch")
	await _wait(3)
	_check(loco.state == Locomotion.State.SLIDE, "crouch while sprinting did not start a slide (state %d)" % loco.state)
	_check(_hs() > pre + 1.0, "slide boost missing: %.2f -> %.2f" % [pre, _hs()])
	_check(rig.get_node("Camera3D") != null, "camera")
	var eye0 := loco.eye_height
	await _wait(30)
	_check(loco.eye_height < t.crouch_eye + 0.01 or loco.eye_height < eye0, "camera did not lower in slide (eye %.2f)" % loco.eye_height)
	var s1 := _hs()
	Input.action_release("move_forward")
	await _wait(40)
	var s2 := _hs()
	_check(s2 < s1 and s2 > 0.5 or loco.state != Locomotion.State.SLIDE, "slide speed did not decay %.2f -> %.2f" % [s1, s2])
	# A12: when the slide ends (speed ran out) the player stands up on its own, even though crouch is still held
	await _until(func() -> bool: return loco.state != Locomotion.State.SLIDE, 400)
	await _wait(50)
	_check(loco.state == Locomotion.State.GROUND and not loco.crouching, "A12: did not auto-stand after the slide ran out with crouch held (state %d, crouching %s)" % [loco.state, loco.crouching])
	Input.action_release("crouch")
	Input.action_release("sprint")
	await _wait(30)
	_check(loco.state == Locomotion.State.GROUND and not loco.crouching, "did not stay standing after releasing crouch (state %d)" % loco.state)
	# cancelled by releasing crouch mid-slide: stands
	await _place(Vector3(0, 0.1, 18))
	await _sprint_forward(40)
	Input.action_press("crouch")
	await _wait(15)
	_check(loco.state == Locomotion.State.SLIDE, "A12: slide did not start for the release test")
	Input.action_release("crouch")
	await _wait(50)
	_check(not loco.crouching and loco.state != Locomotion.State.SLIDE, "A12: not standing after releasing crouch mid-slide (state %d)" % loco.state)
	# blocked headroom: a low ceiling appears over the slide; stays crouched under it, stands once it is gone
	await _place(Vector3(0, 0.1, 18))
	await _sprint_forward(40)
	Input.action_press("crouch")
	await _wait(12)
	var low := StaticBody3D.new()
	low.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4, 0.3, 40)
	cs.shape = bs
	low.add_child(cs)
	low.position = Vector3(0, 1.45, player.global_position.z)   # underside 1.30 m: crouch (1.1) fits, standing (1.8) does not
	player.get_parent().add_child(low)
	await _until(func() -> bool: return loco.state != Locomotion.State.SLIDE, 400)
	Input.action_release("move_forward")
	await _wait(40)
	_check(loco.crouching, "A12: should stay crouched while headroom is blocked")
	low.queue_free()
	await _wait(40)
	_check(not loco.crouching, "A12: did not stand once headroom was clear")
	Input.action_release("crouch")
	Input.action_release("sprint")
	await _wait(30)

func _test_slide_hop() -> void:
	print("-- slide hop")
	await _place(Vector3(0, 0.1, 18))
	await _sprint_forward(40)
	Input.action_press("crouch")
	await _wait(25)
	_check(loco.state == Locomotion.State.SLIDE, "slide-hop: not sliding")
	var s := _hs()
	await _tap("jump", 2)
	await _wait(2)
	_check(loco.state == Locomotion.State.AIR, "slide-hop: jump out of slide failed (state %d)" % loco.state)
	_check(_hs() > s * 0.93, "slide-hop lost momentum %.2f -> %.2f" % [s, _hs()])
	Input.action_release("crouch")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _wait(80)

func _test_double_jump() -> void:
	print("-- double jump")
	await _place(Vector3(0, 0.1, 14))
	_check(loco.air_jumps_left == t.air_jumps, "air jumps not full on ground")
	Input.action_press("move_forward")
	await _wait(30)
	var h0 := _hs()
	await _tap("jump", 2)
	await _wait(20)
	var vy_before := player.velocity.y
	await _tap("jump", 2)
	await _wait(1)
	_check(player.velocity.y > vy_before + 3.0, "double jump gave no lift (%.2f -> %.2f)" % [vy_before, player.velocity.y])
	_check(loco.air_jumps_left == 0, "air jump not consumed")
	_check(_hs() > h0 * 0.9, "double jump killed horizontal momentum")
	var vy2 := player.velocity.y
	await _wait(4)
	await _tap("jump", 2)
	_check(player.velocity.y < vy2, "a third jump must not exist")
	await _until(func() -> bool: return player.is_on_floor(), 200)
	await _wait(3)
	_check(loco.air_jumps_left == t.air_jumps, "air jump not refreshed on landing")
	Input.action_release("move_forward")
	await _wait(20)

func _wall_edge_x() -> float:
	return -5.2   # RunWall east face is x = -5.75; player centre 0.55 m off it

func _test_wallrun() -> void:
	print("-- wallrun / walljump")
	# start airborne beside RunWall (x=-6, z -3..11), running -Z at sprint speed
	await _place(Vector3(_wall_edge_x(), 3.2, 10.8), 0.0, Vector3(0, 0.0, -6.5), 1)
	Input.action_press("move_forward")
	var up := await _until(func() -> bool: return loco.state == Locomotion.State.WALLRUN, 30)
	_check(up >= 0, "wallrun did not start")
	_check(loco.roll_target < -0.05, "wallrun camera should tilt away from the wall (roll %.3f)" % loco.roll_target)
	_check(loco.air_jumps_left == t.air_jumps, "wallrun must refresh the double jump")
	var y0 := player.global_position.y
	await _wait(60)   # 0.5 s
	_check(loco.state == Locomotion.State.WALLRUN, "wallrun ended early")
	var fall := y0 - player.global_position.y
	_check(fall < 0.4, "wallrun gravity not reduced (fell %.2f in 0.5 s)" % fall)
	var ended := await _until(func() -> bool: return loco.state != Locomotion.State.WALLRUN, 200)
	var dur := (60.0 + ended) / 120.0 + (up / 120.0)
	_check(ended >= 0 and dur > 1.5 and dur < 2.1, "wallrun duration %.2f s (ended=%d), expected ~%.2f" % [dur, ended, t.wallrun_max_time])
	# cannot immediately re-run the same wall
	await _place(Vector3(_wall_edge_x(), 3.2, 10.8), 0.0, Vector3(0, 0.0, -6.5), 1)
	loco._wall_lock_id = 0
	# (re)run once for real, then time out, then retry at once on the same wall
	Input.action_press("move_forward")
	await _until(func() -> bool: return loco.state == Locomotion.State.WALLRUN, 30)
	await _until(func() -> bool: return loco.state != Locomotion.State.WALLRUN, 260)
	var z_end := player.global_position.z
	player.global_position = Vector3(_wall_edge_x(), player.global_position.y, 10.0)
	player.velocity = Vector3(0, 0.5, -8.5)
	await _wait(12)
	_check(loco.state != Locomotion.State.WALLRUN, "same wall re-run immediately after timeout (z_end %.1f)" % z_end)
	# chain to another wall (RunWallW face x = -10.25)
	await _place(Vector3(-9.7, 3.2, 8.0), 0.0, Vector3(0, 0.0, -6.5), 1)
	Input.action_press("move_forward")
	var chained := await _until(func() -> bool: return loco.state == Locomotion.State.WALLRUN, 30)
	_check(chained >= 0, "could not chain onto another wall")
	# walljump: away + up, forward speed kept, double jump refreshed
	var fwd := absf(player.velocity.z)
	await _wait(20)
	var vz := absf(player.velocity.z)
	await _tap("jump", 2)
	await _wait(1)
	_check(loco.state == Locomotion.State.AIR, "walljump: not airborne (state %d)" % loco.state)
	_check(player.velocity.x > t.walljump_push * 0.8 and player.velocity.y > t.walljump_up * 0.7,
			"walljump push wrong: %s" % str(player.velocity))
	_check(absf(player.velocity.z) > vz * 0.85, "walljump lost forward speed %.2f -> %.2f (entry %.2f)" % [vz, absf(player.velocity.z), fwd])
	_check(loco.air_jumps_left == t.air_jumps, "walljump must refresh the double jump")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _wait(120)

func _test_mantle() -> void:
	print("-- mantle / vault")
	# Ledge1 (top 1.5 m): z 13..15, x 4.5..7.5. Run toward -Z, jump when close.
	await _mantle_try(Vector3(6, 0.1, 17.5), true, 1.5, "1.5 m ledge")
	await _mantle_try(Vector3(10, 0.1, 17.5), true, 1.9, "1.9 m ledge")
	await _mantle_try(Vector3(14, 0.1, 17.5), true, 2.3, "2.3 m ledge (jump + mantle)")
	await _mantle_try(Vector3(-14, 0.1, 19.6), false, 4.0, "4.0 m ledge (too high)")
	# vault block 0.8 m at (-8, z 15.7..16.3): keeps speed
	await _place(Vector3(-8, 0.1, 19.6))
	await _sprint_forward(8)
	var entry := _hs()
	var saw_mantle := false
	var min_h := 99.0
	var passed := false
	for i in 120:
		if player.global_position.z < 17.05 and Input.is_action_pressed("jump") == false and i < 119 and not saw_mantle:
			Input.action_press("jump")
		saw_mantle = saw_mantle or loco.state == Locomotion.State.MANTLE
		if saw_mantle and loco.state != Locomotion.State.MANTLE:
			min_h = minf(min_h, _hs())
		if player.global_position.z < 15.2:
			passed = true
			break
		await get_tree().physics_frame
	Input.action_release("jump")
	_check(saw_mantle and passed, "vault block not crossed (mantle %s, passed %s)" % [saw_mantle, passed])
	_check(_hs() > entry * 0.7, "vault stopped the player: %.2f -> %.2f" % [entry, _hs()])
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _wait(40)

func _mantle_try(pos: Vector3, expect: bool, height: float, label: String) -> void:
	await _place(pos)
	Input.action_press("move_forward")
	await _until(func() -> bool: return player.global_position.z < pos.z - 1.0 and player.global_position.z < 16.3 or player.global_position.z < 17.0 and pos.z > 19.0, 200)
	await _tap("jump", 2)
	var saw := false
	var ticks := 0
	var end_pos := Vector3.ZERO
	var max_y := 0.0
	for i in 120:
		if loco.state == Locomotion.State.MANTLE:
			saw = true
			ticks += 1
		elif saw and end_pos == Vector3.ZERO:
			end_pos = player.global_position
		max_y = maxf(max_y, player.global_position.y)
		await get_tree().physics_frame
	if expect:
		_check(saw, "%s: no mantle" % label)
		_check(end_pos.y > height - 0.15 and end_pos.y < height + 0.4, "%s: did not end on top (end y %.2f)" % [label, end_pos.y])
		var secs := ticks / 120.0
		_check(secs >= 0.2 and secs <= 0.4, "%s: mantle took %.2f s" % [label, secs])
	else:
		_check(not saw and max_y < 2.0, "%s: should not be mantled (max y %.2f, mantle %s)" % [label, max_y, saw])
	Input.action_release("move_forward")
	await _wait(60)

func _test_toggle_crouch_slide() -> void:
	print("-- toggle crouch slide")
	GameSettings.set_value(&"crouch_toggle", true, false)
	GameSettings.set_value(&"sprint_toggle", false, false)
	await _place(Vector3(0, 0.1, 18))
	await _sprint_forward(40)
	await _tap("crouch", 3)   # one press = toggle on
	await _wait(10)
	_check(loco.state == Locomotion.State.SLIDE, "toggle crouch while sprinting did not slide (state %d)" % loco.state)
	await _until(func() -> bool: return loco.state != Locomotion.State.SLIDE, 600)
	await _wait(50)
	_check(not loco.crouching and loco.state != Locomotion.State.SLIDE, "A12: toggle: slide end must auto-stand (state %d)" % loco.state)
	await _tap("crouch", 3)   # the next press crouches normally again
	await _wait(40)
	_check(loco.crouching, "toggle: a new press after the auto-stand should crouch")
	await _tap("crouch", 3)
	await _wait(50)
	_check(not loco.crouching, "toggle: second press should stand")
	# toggle: pressing again mid-slide ends it into standing
	Input.action_release("move_forward")
	await _place(Vector3(0, 0.1, 18))
	await _sprint_forward(40)
	await _tap("crouch", 3)
	await _wait(15)
	_check(loco.state == Locomotion.State.SLIDE, "toggle slide 2 not started")
	await _tap("crouch", 3)
	await _wait(60)
	_check(not loco.crouching and loco.state != Locomotion.State.SLIDE, "toggle: press during slide should end it standing (state %d)" % loco.state)
	GameSettings.set_value(&"crouch_toggle", false, false)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _wait(10)

func _test_chain() -> void:
	print("-- chain")
	# sprint -> slide -> jump -> wallrun -> walljump -> land -> slide, hold-style inputs, no scripted velocity
	await _place(Vector3(_wall_edge_x(), 0.1, 15.6))
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var seen := {}
	var max_h := 0.0
	var phase := 0
	var jumped_wall := false
	var slides := 0
	var prev_state := -1
	for i in 900:
		await get_tree().physics_frame
		var s := loco.state
		seen[s] = true
		max_h = maxf(max_h, _hs())
		if s == Locomotion.State.SLIDE and prev_state != Locomotion.State.SLIDE:
			slides += 1
		prev_state = s
		match phase:
			0:
				if _hs() > t.slide_min_speed + 1.0 and i > 12:
					Input.action_press("crouch")
					phase = 1
			1:
				if s == Locomotion.State.SLIDE and loco.slide_time() > 0.12:
					Input.action_press("jump")
					phase = 2
			2:
				Input.action_release("jump")
				if s == Locomotion.State.WALLRUN:
					phase = 3
			3:
				if s == Locomotion.State.WALLRUN and loco.wallrun_time() > 0.25:
					Input.action_press("jump")
					jumped_wall = true
					phase = 4
			4:
				Input.action_release("jump")
				if player.is_on_floor():
					phase = 5
			5:
				if slides >= 2 or i > 880:
					break
		if phase == 4 and s != Locomotion.State.AIR and s != Locomotion.State.WALLRUN and player.is_on_floor():
			phase = 5
	Input.action_release("jump")
	Input.action_release("crouch")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	print("   chain phase %d slides %d max h-speed %.2f states %s" % [phase, slides, max_h, str(seen.keys())])
	_check(seen.has(Locomotion.State.SLIDE) and seen.has(Locomotion.State.WALLRUN), "chain missed slide/wallrun states")
	_check(jumped_wall, "chain never reached the walljump")
	_check(max_h < t.soft_cap_speed * 1.1, "chain exceeded the soft speed cap: %.2f" % max_h)
	await _wait(30)

## All transitions below are driven by player commands. No velocity injection,
## simulated button handlers or forced ability state inside either route.
func _feed(src: ScriptedInputSource, count: int, buttons: int, aim := Vector3.INF) -> void:
	var c := InputCmd.new()
	c.move = Vector2.UP
	c.buttons = buttons
	if aim.is_finite():
		var ray := (aim - player.global_position - Vector3.UP * loco.eye_height).normalized()
		c.yaw = atan2(-ray.x, -ray.z)
		c.pitch = asin(clampf(ray.y, -1.0, 1.0))
	for i in count:
		src.push(c)
	await _wait(count)

func _scripted_chain() -> void:
	print("-- scripted movement, live contacts and reload")
	var local := player.input
	var src := ScriptedInputSource.new()
	const RUN := InputCmd.B.SPRINT
	const SLIDE := RUN | InputCmd.B.CROUCH
	player.reset_traversal()
	await _place(Vector3(_wall_edge_x(), 0.1, 15.6))
	player.input = src
	await _feed(src, 18, RUN)
	_check(loco.state == Locomotion.State.SPRINT, "scripted sprint")
	await _feed(src, 16, SLIDE)
	_check(loco.is_sliding(), "scripted slide")
	await _feed(src, 1, SLIDE | InputCmd.B.JUMP)
	for i in 42:
		if loco.is_wallrunning():
			break
		await _feed(src, 1, RUN)
	_check(loco.is_wallrunning(), "scripted slide hop to wall")
	var pillar := Vector3(-3.0, 5.0, 0.0)
	for i in 32:
		await _feed(src, 1, RUN | InputCmd.B.GRAPPLE, pillar)
		if player.grapple.is_attached():
			break
	_check(player.grapple.is_attached() and not loco.is_wallrunning(), "scripted wall to rope")
	_check(loco._wall_lock_t > 0.0 and loco._wall_coyote <= 0.0, "wall charge retained on rope")
	var before := _hs()
	await _feed(src, 1, RUN | InputCmd.B.GRAPPLE | InputCmd.B.JUMP, pillar)
	_check(not loco.is_grappling() and not loco.is_wallrunning() and player.velocity.y > 0, "rope dismount")
	_check(_hs() >= before * 0.9, "rope dismount lost momentum")
	player.input = local
	player.reset_traversal()
	await _place(Vector3(0, 0.1, 18))
	player.input = src
	var gun := player.weapon_holder.state()
	gun.mag = 0
	var total := player.weapon_holder.total_ammo()
	await _feed(src, 24, RUN)
	await _feed(src, 8, SLIDE | InputCmd.B.RELOAD)
	_check(gun.reloading and loco.is_sliding(), "slide reload never began")
	await _feed(src, 1, SLIDE | InputCmd.B.KICK)
	_check(player.kick.cooldown > 0.0, "kick unavailable during slide")
	await _feed(src, 1, RUN | InputCmd.B.ROLL)
	_check(loco.is_rolling() and not loco.is_sliding(), "dash lost on crouch release")
	_check(not player.kick.leg.visible and player.kick._contact_left <= 0.0, "dash left a pending kick")
	_check(not gun.reloading and gun.mag > 0 and player.weapon_holder.total_ammo() == total, "dash reload transfer")
	await _feed(src, 1, RUN | InputCmd.B.KICK)
	_check(not player.kick.leg.visible, "strike overlapped dash")
	await _feed(src, 51, RUN)
	_check(not loco.is_rolling() and _hs() >= t.sprint_speed * 0.9, "dash exit lost sprint")
	await _feed(src, 1, RUN | InputCmd.B.ROLL)
	_check(not loco.is_rolling() and loco.roll_cooldown > 0, "second dash bypassed cooldown")
	await _feed(src, ceili(player.kick.cooldown * Engine.physics_ticks_per_second) + 2, RUN)
	await _feed(src, 1, RUN | InputCmd.B.KICK)
	_check(player.kick.cooldown > 0.0, "kick failed to recover after dash")
	_check(src.misses == 0, "missing scripted commands")
	player.input = local
