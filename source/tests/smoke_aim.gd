extends Node
const _ML := preload("res://game/core/mouse_lock.gd")
## T1.11 integration (headless, real scene): godot --headless --path . res://tests/smoke_aim.tscn
## Aim accuracy at input time, revolver rate/recoil return, ADS sight centering, wheel switch, ammo drops, aim assist.

var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _event(action: String, pressed := true) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	Input.parse_input_event(e)

func _look_at(rig: CameraRig, target: Vector3) -> void:
	var d := target - rig.camera.global_position
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(d.y / d.length())

func _mouse(dx: float, dy := 0.0) -> void:
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(dx, dy)
	Input.parse_input_event(m)

func _ready() -> void:
	Loadout.reset(false) # This scene measures the revolver and pump regardless of saved loadout.
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	_ML.capture()
	Input.use_accumulated_input = false   # events dispatch synchronously: click lands in the same frame as the flick
	await _wait(30)
	GameSettings.set_value(&"aim_assist", false, false)
	var player := main.get_node("Player") as Player
	var rig := player.camera_rig
	var h := player.weapon_holder
	var dummy := main.get_node("TestRoom/Dummy1") as TargetDummy
	var dummy_center := dummy.global_position + Vector3(0, 0.9, 0)
	var px := RigPx.new(rig)
	# --- 1. aim at input time: mouse motion and click in the same frame, before any _process ran
	for off in [0.04, -0.06, 0.1]:
		_look_at(rig, dummy_center)
		rig.yaw += off
		await get_tree().process_frame
		await get_tree().process_frame   # rendered camera now shows the off-target view
		var hp := dummy.damageable.health
		var shots := h.shots_fired
		_mouse(off / px.yaw_per_px())     # flick onto the target ...
		_event("fire")                     # ... and click in the same frame
		_event("fire", false)
		_check(h.shots_fired == shots + 1, "click did not fire at input time (off %.2f)" % off)
		var hit: Dictionary = h.last_shot.get("hit", {})
		var col: Object = hit.get("collider")
		_check(col is Hitbox and (col as Hitbox).damageable == dummy.damageable, "flick+click missed the dummy (off %.2f)" % off)
		var expect := Basis.from_euler(Vector3(rig.pitch, rig.yaw, 0.0)) * Vector3.FORWARD
		_check((h.last_shot["dir"] as Vector3).angle_to(expect) < 0.0005, "ray differs from look direction by %.4f rad" % (h.last_shot["dir"] as Vector3).angle_to(expect))
		if not hit.is_empty():
			var to_hit: Vector3 = (hit["position"] as Vector3) - (h.last_shot["origin"] as Vector3)
			_check(to_hit.angle_to(h.last_shot["dir"]) < 0.0005, "hit point is off the centre ray")
		await get_tree().create_timer(0.7).timeout
		dummy.damageable.reset()
	# --- 2. revolver: 0.55 s interval, kick up and fully back, no screen shake from own shots
	var def := h.state().def
	_check(is_equal_approx(def.fire_interval, 0.55), "revolver fire interval %.2f" % def.fire_interval)
	h.states[0].mag = 6
	_look_at(rig, Vector3(0, 1.5, -30))
	await get_tree().process_frame
	var pitch0 := rig.pitch
	var yaw0 := rig.yaw
	var s0 := h.shots_fired
	_event("fire")
	_event("fire", false)
	var elapsed := 0.0
	var peak := 0.0
	var pressed_early := false
	var pressed_late := false
	while elapsed < 0.72:
		await get_tree().process_frame
		peak = maxf(peak, rig.recoil_residual_deg())
		elapsed += get_process_delta_time()
		var dt := elapsed * 1000.0
		if not pressed_early and dt > 100:
			pressed_early = true
			_event("fire")
			_event("fire", false)
		if dt > 600 and dt < 650 and h.shots_fired == s0 + 1 and not pressed_late:
			pressed_late = true
			_event("fire")
			_event("fire", false)
	_check(s0 + 1 == h.shots_fired - (1 if pressed_late else 0), "click at 0.1 s must not fire (shots %d -> %d)" % [s0, h.shots_fired])
	_check(pressed_late and h.shots_fired == s0 + 2, "click after the 0.55 s interval must fire")
	_check(peak > 1.5, "camera kick too small: %.2f deg" % peak)
	_check(rig._trauma == 0.0, "own revolver shots must not shake the screen")
	await get_tree().create_timer(0.62).timeout
	_check(rig.recoil_residual_deg() < 0.02, "camera did not return to the aim point: %.3f deg left" % rig.recoil_residual_deg())
	_check(rig.pitch == pitch0 and rig.yaw == yaw0, "recoil changed the real aim (drift)")
	# --- 3. ADS: sight exactly at screen centre, small zoom, no accuracy change
	Input.action_press("ads")
	await get_tree().create_timer(0.6).timeout
	for v in h.views:
		var sp: Vector3 = v.ads_pos() + v.sight_local()
		_check(absf(sp.x) < 0.0005 and absf(sp.y) < 0.0005, "%s sight off centre in view space (%.4f, %.4f)" % [v.style, sp.x, sp.y])
	var sight_cam := rig.camera.to_local(h.view.to_global(h.view.sight_local()))
	_check(absf(sight_cam.x) < 0.002 and absf(sight_cam.y) < 0.002, "ADS sight not at the crosshair: camera space (%.4f, %.4f)" % [sight_cam.x, sight_cam.y])
	_check(rig.camera.fov < float(GameSettings.get_value(&"fov")) - 3.0 and rig.camera.fov > float(GameSettings.get_value(&"fov")) * 0.7, "ADS zoom should be small (fov %.1f)" % rig.camera.fov)
	Input.action_release("ads")
	await _wait(30)
	# --- 4. wheel switch cycles the two slots, HUD signal carries the def
	var got: Array = []
	var cb := func(w: Resource) -> void: got.append(w)
	Events.weapon_changed.connect(cb)
	_check(h.current == 0, "should start on slot 1")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	Input.parse_input_event(wheel)
	_check(h.current == 1 and got.size() == 1 and (got[0] as WeaponDef).display_name == "Pump Shotgun" and (got[0] as WeaponDef).id == &"pump", "wheel down must select the pump shotgun")
	_check(h.view.style == &"pump" and h.views[0].visible == false, "slot 2 must show its own viewmodel")
	wheel = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	_check(h.current == 0 and got.size() == 2, "wheel up must go back to slot 1")
	Input.parse_input_event(wheel.duplicate())
	_check(h.current == 1, "wheel must wrap around")
	_event("weapon_1")
	Events.weapon_changed.disconnect(cb)
	_check(h.current == 0, "key 1 selects slot 1")
	await _wait(60)
	# --- 5. ammo: dummy death drops one pickup, walking over it refills reserve, it despawns after its lifetime
	for n in get_tree().get_nodes_in_group(&"ammo_drop"):
		n.queue_free()
	await _wait(2)
	h.states[0].reserve = 0
	h.states[1].reserve = 0
	var kill := main.get_node("TestRoom/Dummy2") as TargetDummy
	kill.damageable.take_damage(500.0, {"player_shot": true})
	await _wait(2)
	var drops := get_tree().get_nodes_in_group(&"ammo_drop")
	_check(drops.size() == 1, "dead dummy must drop exactly one pickup (%d)" % drops.size())
	if drops.size() == 1:
		var drop := drops[0] as AmmoDrop
		_check(not main.get_node("TestRoom").has_node("AmmoCrate0"), "ammo crates must be gone")
		player.global_position = drop.global_position + Vector3(0.4, 0.05, 0)
		await _wait(6)
		_check(h.states[0].reserve > 0 and h.states[1].reserve > 0, "pickup gave no reserve (%d/%d)" % [h.states[0].reserve, h.states[1].reserve])
		_check(not is_instance_valid(drop) or drop.is_queued_for_deletion(), "collected pickup must disappear")
	player.global_position = Vector3(0, 0.1, 15)
	var lone := AmmoDrop.new()
	lone.lifetime = 0.3
	main.get_node("TestRoom").add_child(lone)
	lone.global_position = Vector3(-30, 0, -30)
	await _wait(60)
	_check(not is_instance_valid(lone) or lone.is_queued_for_deletion(), "uncollected pickup must despawn")
	# no softlock: out of ammo everywhere -> a starter drop appears and refills
	for st in h.states:
		st.mag = 0
		st.reserve = 0
	await _wait(300)
	var starter := get_tree().get_nodes_in_group(&"ammo_drop")
	_check(starter.size() == 1, "out of ammo: expected one starter pickup, found %d" % starter.size())
	if starter.size() == 1:
		player.global_position = (starter[0] as Node3D).global_position + Vector3(0.3, 0.05, 0)
		await _wait(8)
		_check(h.total_ammo() > 0, "starter pickup did not restore ammo")
	for st in h.states:
		st.mag = st.def.mag_size
		st.reserve = st.def.reserve_max
	player.global_position = Vector3(0, 0.1, 15)
	await _wait(10)
	# --- 6. aim assist: off = nothing, on = friction near/over the target + slow pull, never a snap
	var assist := rig.assist
	_look_at(rig, dummy_center)
	# Friction reads the camera basis in physics. Several catch-up ticks may
	# run before the render loop copies a scripted yaw into the camera.
	rig.sync_aim(rig.global_position, rig.yaw, rig.pitch)
	await _wait(4)
	_check(assist.sens_scale == 1.0, "aim assist must be off by default")
	GameSettings.set_value(&"aim_assist", true, false)
	GameSettings.set_value(&"aim_assist_strength", 0.35, false)
	await _wait(4)
	_check(assist.sens_scale < 0.85 and assist.sens_scale >= AimAssist.MIN_SENS, "no friction on the target (%.2f)" % assist.sens_scale)
	# Use the actual input path for the flick. Compensate for friction already
	# applied to this event so the camera still turns exactly 0.3 radians.
	var far_yaw := rig.yaw + 0.3
	_mouse(-0.3 / (px.yaw_per_px() * assist.sens_scale))
	_check(absf(angle_difference(rig.camera.global_rotation.y, far_yaw)) < 0.001, "off-target flick did not rotate the camera at input time")
	await _wait(4)
	_check(assist.sens_scale == 1.0, "friction must not act far from a target")
	_look_at(rig, dummy_center)
	rig.sync_aim(rig.global_position, rig.yaw + deg_to_rad(1.8), rig.pitch)
	await _wait(2)
	var before := absf(angle_difference(rig.yaw, atan2(-(dummy_center - rig.camera.global_position).x, -(dummy_center - rig.camera.global_position).z)))
	var yaw_start := rig.yaw
	await get_tree().create_timer(0.5).timeout
	var after := absf(angle_difference(rig.yaw, atan2(-(dummy_center - rig.camera.global_position).x, -(dummy_center - rig.camera.global_position).z)))
	_check(after < before, "magnetism did not pull toward the target")
	_check(absf(rig.yaw - yaw_start) < deg_to_rad(3.0), "aim assist moved the view too fast (snap)")
	GameSettings.set_value(&"aim_assist", false, false)
	if fails.is_empty():
		Input.use_accumulated_input = true
		print("SMOKE AIM PASSED (shots %d)" % h.shots_fired)
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for msg in fails:
			printerr("SMOKE AIM FAIL " + msg)
		get_node("/root/AudioDirector").quit_game(1)

class RigPx:
	var rig: CameraRig
	func _init(r: CameraRig) -> void:
		rig = r
	func yaw_per_px() -> float:
		return CameraRig.RAD_PER_PIXEL * float(GameSettings.get_value(&"sensitivity"))
