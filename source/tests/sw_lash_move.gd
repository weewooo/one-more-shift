extends Node
## A repeatable input and camera trace in the training room.
const U := preload("res://tests/combat_util.gd")
var player: Player
var failures := 0
var steps := 0

func _ready() -> void:
	seed(2048)
	var main := preload("res://game/main.tscn").instantiate()
	add_child(main)
	player = await U.settle(self, main)
	player.locomotion.footstep.connect(func() -> void: steps += 1)
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await U.wait(self, 36)
	_check(steps == 1, "Sprint contact did not match the first 2.5 m")
	await _capture("sprint")
	Input.action_press("crouch")
	await U.wait(self, 24)
	_check(player.locomotion.is_sliding() and steps == 1, "Unexpected footfall in slide")
	await _capture("slide")
	Input.action_press("jump")
	await U.wait(self, 2)
	Input.action_release("jump")
	Input.action_release("crouch")
	await U.wait(self, 30)
	_check(not player.is_on_floor() and player.velocity.y > 0.0, "Missed slide hop")
	await _capture("jump")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await U.wait(self, 72)
	_check(player.is_on_floor(), "Missing landing")
	await _capture("land")
	U.place(player, Vector3(0, 0.1, 15))
	await U.wait(self, 60)
	U.aim(player, Vector3(4, 10.7, 0))
	Input.action_press("grapple")
	await U.wait(self, 48)
	_check(player.grapple.is_attached() and player.grapple.taut, "Winch lost tension during swing")
	await _capture("swing")
	if DisplayServer.get_name() == "headless":
		_rebase()
	Input.action_release("grapple")
	await U.wait(self, 36)
	if DisplayServer.get_name() == "headless":
		await _checks()
	print("SW-MOVE ", "PASSED" if failures == 0 else "FAILED")
	AudioDirector.quit_game(failures)

func _capture(label: String) -> void:
	var cam := player.camera_rig.camera
	print(label, " p=", player.global_position, " v=", player.velocity, " eye=", cam.global_position.y, " fov=", cam.fov, " taut=", player.grapple.taut)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] not in ["before", "after"]:
		failures += 1
		return
	var image := get_viewport().get_texture().get_image()
	var path := "res://docs/reports/SWARM/lash/" + args[0] + "_" + label + ".jpg"
	if image.get_size() != Vector2i(2560, 1440) or image.save_jpg(path, 0.94) != OK:
		failures += 1

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("SW-MOVE FAIL ", message)

func _rebase() -> void:
	var shift := Vector3(2500, 0, -2500)
	var hook := player.grapple
	var eye := player.camera_rig.global_position
	var anchor := hook.anchor
	var speed := player.velocity
	var length := hook.rope_len
	var pts := hook._vis._pts
	var tip := pts[-1] if not pts.is_empty() else Vector3.ZERO
	player.rebase_traversal(shift)
	_check(hook.is_attached() and hook.anchor.distance_to(anchor - shift) < 0.001, "Rebase dropped the anchor")
	_check(player.camera_rig.global_position.distance_to(eye - shift) < 0.001, "Rebase left the camera behind")
	_check(not pts.is_empty() and hook._vis._pts[-1].distance_to(tip - shift) < 0.001, "Cable stayed in the old room")
	_check(hook.rope_len == length and player.velocity == speed, "Rebase changed swing energy")
	player.rebase_traversal(-shift)
	var room := Node3D.new()
	room.position = shift
	add_child(room)
	var barrel := ExplosiveBarrel.new()
	var home := Vector3(3, 0.5, 6)
	barrel.position = home
	room.add_child(barrel)
	room.position -= shift
	barrel.remove_from_group(Launch.PROP_GROUP)
	barrel.position = Vector3.ZERO
	barrel._respawn()
	_check(barrel.global_position.distance_to(home) < 0.001, "Respawn used stale world coordinates")
	room.queue_free()

func _checks() -> void:
	var rig := player.camera_rig
	var loco := player.locomotion
	var t := loco.tuning
	U.place(player, Vector3(0, 0.1, 15))
	rig.yaw = 0.0
	rig.pitch = 0.0
	await U.wait(self, 60)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await U.wait(self, 40)
	Input.action_press("crouch")
	await U.wait(self, 24)
	var entry := MovementMath.hspeed(player.velocity)
	_check(loco.is_sliding(), "Could not initiate a slide")
	Input.action_release("crouch")
	Input.action_press("jump")
	await U.wait(self, 1)
	print("Release hop horizontal ", entry, " -> ", MovementMath.hspeed(player.velocity), " vertical ", player.velocity.y)
	_check(player.velocity.y > 0.0 and MovementMath.hspeed(player.velocity) >= entry - 0.01,
			"Simultaneous crouch release and jump lost a tick or speed")
	Input.action_release("jump")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await U.wait(self, 120)
	# Fall slowly past a low ledge. The floor is close but later than the jump buffer.
	U.place(player, Vector3(0, 0.46, 14))
	await U.wait(self, 2)
	loco._coyote = 0.0
	Input.action_press("jump")
	await U.wait(self, 1)
	Input.action_release("jump")
	_check(player.velocity.y > 0.0 and loco.air_jumps_left == 0, "A near-ground press was lost before landing")
	await U.wait(self, 110)
	var reeled := MovementMath.rope_step(Vector3(7, 0, -12), Vector3(0, 0, 9.9), Vector3.ZERO, 10.0, t, 1.0 / 120.0)
	_check(reeled.taut and absf(reeled.length - 9.9) < 0.001, "Winch followed the player but reported slack")
	var slack := MovementMath.rope_step(Vector3(7, 0, -23), Vector3(0, 0, 9.75), Vector3.ZERO, 10.0, t, 1.0 / 120.0)
	_check(not slack.taut and slack.vel == Vector3(7, 0, -23), "Fast inward motion must outrun the winch")
	var peaks := PackedFloat32Array()
	for fps in [30, 60, 120, 240]:
		rig._dip = 0.0
		rig._dip_vel = 0.0
		rig._on_landed(t.landing_full_speed)
		var peak := 0.0
		for i in fps:
			rig._camera_offset_y(1.0 / fps)
			peak = maxf(peak, absf(rig._dip))
		peaks.append(peak)
		print("Landing ", fps, " fps peak cm ", snappedf(peak * 100.0, 0.01))
	peaks.sort()
	_check(peaks[-1] - peaks[0] < 0.002, "Landing strength varies with frame rate")
	_check(absf(peaks[0] - t.landing_dip) < 0.007, "Landing dip ignores configured full strength")
	GameSettings.set_value(&"motion_scale", 0.0, false)
	player.kick.try_kick()
	await U.wait(self, 6)
	_check(absf(rig._recoil_pitch) < 0.0001, "Reduced motion still pitches camera on kick")
	_check(is_zero_approx(rig._shake_p) and is_zero_approx(rig._shake_y), "Reduced motion still shakes the view")
	# Arena teleports the live player. A mantle from the old room must not resume.
	loco._mantling = true
	loco._mantle_start = Vector3(2510, 0, 2510)
	loco._mantle_end = Vector3(2510, 2, 2508)
	loco.rebase(Vector3(2500, 0, 2500))
	_check(loco._mantle_start == Vector3(10, 0, 10) and loco._mantle_end == Vector3(10, 2, 8), "Mantle path was not rebased")
	loco._slide_cd = 0.6
	loco._mantle_cd = 0.2
	var cooldown := player.kick.cooldown
	player.reset_traversal()
	_check(not loco.is_mantling() and not loco.is_sliding() and not loco.is_wallrunning(), "Teleport retained traversal")
	_check(loco._slide_cd == 0.6 and loco._mantle_cd == 0.2 and player.kick.cooldown == cooldown, "Teleport reset cooldowns")
	_pad_check()

## Drive the actual InputMap actions through the camera's render-frame path.
## 0.4 s is long enough to expose Standard's boost without hitting the pitch limit.
func _pad_check() -> void:
	var rig := player.camera_rig
	GameSettings.set_value(&"pad_curve_mode", 1, false)
	GameSettings.set_value(&"pad_deadzone", 0.14, false)
	GameSettings.set_value(&"pad_sensitivity", 1.0, false)
	GameSettings.set_value(&"pad_ads_sensitivity", 0.8, false)
	GameSettings.set_value(&"ads_sensitivity", 0.4, false)
	GameSettings.set_value(&"pad_scope_sensitivity", 0.5, false)
	GameSettings.set_value(&"aim_assist_pad", false, false)
	GameSettings.set_value(&"invert_y", false, false)
	rig.assist.reset()
	var t := player.locomotion.tuning
	for fps in [30, 60, 120, 240]:
		var rates := PackedFloat32Array()
		for value: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var rate := _pad_rate(Vector2(value, 0), fps)
			var expected := t.pad_yaw_deg * maxf(0.0, (value - 0.14) / 0.86)
			_check(absf(rate.x - expected) < 0.001 and is_zero_approx(rate.y), "Linear response at %d fps" % fps)
			rates.append(rate.x)
		_check(_pad_rate(Vector2(0.09, 0.09), fps) == Vector2.ZERO, "Stick drift inside radial deadzone")
		var diagonal := _pad_rate(Vector2(1, -1), fps)
		var unit := Vector2(diagonal.x / t.pad_yaw_deg, diagonal.y / t.pad_pitch_deg)
		_check(unit.distance_to(Vector2(1, -1).normalized()) < 0.00001, "Diagonal speed differs")
		rig.ads = true
		rig.scope_sens = 0.625
		var scoped := _pad_rate(Vector2.LEFT, fps)
		_check(absf(scoped.x + t.pad_yaw_deg * 0.5) < 0.001, "Controller ADS leaked mouse sensitivity")
		rig.ads = false
		rig.scope_sens = 1.0
		print("PAD LINEAR fps=", fps, " yaw d/s=", rates, " diagonal=", diagonal, " scoped=", scoped.x)
	GameSettings.set_value(&"pad_deadzone", 0.0, false)
	_check(absf(_pad_rate(Vector2(0.25, 0), 60).x - t.pad_yaw_deg * 0.25) < 0.001, "Zero deadzone lost travel")
	GameSettings.set_value(&"pad_curve_mode", 0, false)
	_check(absf(_pad_rate(Vector2(0.5, 0), 60).x - t.pad_yaw_deg * 0.25) < 0.001, "Standard curve changed")
	_check(_pad_rate(Vector2.RIGHT, 60).x > t.pad_yaw_deg, "Standard boost lost")

func _pad_rate(axis: Vector2, fps: int) -> Vector2:
	var rig := player.camera_rig
	rig.yaw = 0.0
	rig.pitch = 0.0
	var horizontal := &"look_right" if axis.x >= 0.0 else &"look_left"
	var vertical := &"look_down" if axis.y >= 0.0 else &"look_up"
	if axis.x != 0.0:
		Input.action_press(horizontal, absf(axis.x))
	if axis.y != 0.0:
		Input.action_press(vertical, absf(axis.y))
	var count := roundi(0.4 * fps)
	var first := Vector2.ZERO
	for tick in count:
		rig._pad_look(1.0 / fps)
		if tick == 0:
			first = Vector2(rig.yaw, rig.pitch)
	var end := Vector2(rig.yaw, rig.pitch)
	if GameSettings.get_value(&"pad_curve_mode") == 1:
		_check((first * count).distance_to(end) < 0.00001, "Linear has acceleration or damping")
	Input.action_release(horizontal)
	Input.action_release(vertical)
	rig._pad_look(1.0 / fps)
	_check(not rig.pad_steering and Vector2(rig.yaw, rig.pitch) == end, "Stick coasts after release")
	return -end * (rad_to_deg(1.0) * fps / count)
