class_name CameraRig
extends Node3D
const _ML := preload("res://game/core/mouse_lock.gd")
## Mouse look + camera. Top-level and not physics-interpolated: yaw/pitch apply instantly from raw input,
## position follows the player's interpolated transform each rendered frame.

const RAD_PER_PIXEL := 0.0022
const PITCH_LIMIT := deg_to_rad(89.0)

@export var player: CharacterBody3D
@export var locomotion: Locomotion
@onready var camera: Camera3D = $Camera3D

var yaw := 0.0
var pitch := 0.0
var ads := false
var scope_sens := 1.0     ## 1.0 = no magnified optic, anything else = scoped (set by WeaponHolder)
## Same hand movement, same way across the screen, whatever the zoom. At the default ADS setting of 0.8 that is exactly the hip speed.
const ADS_EVEN := 1.25
var _zoom := 1.0           ## smoothed zoom factor of the aim, without recoil and speed effects
var _recoil_pitch := 0.0   ## radians, visible kick: chases the targets below (smooth rise), then recovers
var _recoil_yaw := 0.0
var _punch := Vector3.ZERO
var _punch_velocity := Vector3.ZERO
var _omega := 0.0
var _back := 0.0           ## m the eye is behind its place after a shot
var _back_goal := 0.0
const BACK_RISE := 75.0    ## 1/s
const BACK_SETTLE := 11.0
var _impact := Vector3.ZERO        ## camera hit of a kick or a hazard kill (pitch, yaw, roll), returns by itself
var _impact_velocity := Vector3.ZERO
var _impact_omega := 45.0
var _kick_pitch := 0.0     ## kick targets: decay exponentially (recovery)
var _kick_yaw := 0.0
var _trauma := 0.0         ## screen shake 0..1, shake strength = trauma^2
var _shake_t := 0.0
var _shake_p := 0.0       ## cached shake aim offsets + total roll (rad): lets mouse look re-apply the rotation at input time
var _shake_y := 0.0
var _roll_total := 0.0
var assist: AimAssist
const KICK_RISE := 55.0    ## 1/s: how fast the view follows the kick up
const SHAKE_ROLL := deg_to_rad(1.6)
const SHAKE_AIM := deg_to_rad(0.5)
const SHAKE_OFFSET := 0.012
var _recovery := 9.0
var _climb := 0.0          ## recovery while a string of shots goes on, for the next _climb_t seconds
var _climb_t := 0.0
var _fov_scale := 1.0
var _roll_fx := 0.0        ## smoothed state roll (slide lean, wallrun tilt), radians
var _bob_amp := 0.0
var _roll_dip := 0.0
var _leans: Array[Vector4] = []   ## short rolls of a landing, a ledge, the end of a slide: age, degrees, up, back
const LEAN_MOST := 1.0            ## deg, all of them together
var _dip := 0.0            ## landing dip: spring (m)
var _dip_vel := 0.0
var _fov_kick := 0.0
const DIP_OMEGA := 12.0   ## a critically damped landing reaches maximum travel after 83 ms
const LookMath := preload("res://game/player/look_math.gd")
var _flinch := Vector3.ZERO  ## damage flinch (pitch, yaw, roll) radians, decays at _flinch_rec
var _flinch_rec := 10.0
var _death_t := -1.0       ## >= 0 while the death fall plays (seconds since death)
var death_pace := 1.0      ## speed of that fall: 0 while the picture stands, then slow (fx/juice_stop.gd)
var _death: HealthTuning
var _death_eye0 := 0.0
var _death_pitch0 := 0.0
var _death_pitch_end := 0.0
var _death_roll0 := 0.0
var _death_roll_end := 0.0
var _edge_t := 0.0         ## s the look stick has been held at the edge (turn boost)
var pad_steering := false
var pad_look := false      ## last look input came from the gamepad stick (aim assist reads this)
var net_offset := Vector3.ZERO   ## visual correction after a net reconcile (PlayerNet decays it): the view glides instead of snapping

@onready var _settings: Node = get_node("/root/GameSettings")   ## by path: test runners compile this before the autoloads exist

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	_sync_view_distance()
	_settings.changed.connect(_sync_view_distance)
	_ML.capture()
	locomotion.landed.connect(_on_landed)
	assist = AimAssist.new()
	assist.rig = self
	add_child(assist)

## Hip fire and magnified optics share this projection. Leave the separate
## menu and weapon preview cameras alone.
func _sync_view_distance(key: StringName = &"gfx_view_distance") -> void:
	if key == &"gfx_view_distance":
		camera.far = float(_settings.get_value(key))

func _on_landed(impact: float) -> void:
	var t := locomotion.tuning
	var strength := pow(clampf((impact - t.landing_min_speed) / (t.landing_full_speed - t.landing_min_speed), 0.0, 1.0), t.landing_curve)
	_dip_vel -= strength * t.landing_dip * DIP_OMEGA * exp(1.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and ToggleState.input_live() and _death_t < 0.0 and _local_look():
		if pad_look:
			assist.reset()
		pad_look = false
		pad_steering = false
		_edge_t = 0.0
		var s := RAD_PER_PIXEL * float(_settings.get_value(&"sensitivity"))
		if ads:
			s *= float(_settings.get_value(&"ads_sensitivity")) * ADS_EVEN
			if scope_sens != 1.0:
				s *= float(_settings.get_value(&"scope_sensitivity"))
		s *= zoom_speed() * assist.sens_scale   # aim assist friction (1.0 when off)
		# Mouse counts must not change with viewport stretch. Synthetic inputs
		# and some devices populate only relative.
		var rel: Vector2 = event.screen_relative if event.screen_relative != Vector2.ZERO else event.relative
		var inv := -1.0 if _settings.get_value(&"invert_y") else 1.0
		yaw -= rel.x * s
		pitch = clampf(pitch - rel.y * s * inv, -PITCH_LIMIT, PITCH_LIMIT)
		_apply_rotation()   # the camera (= the shot ray) is current at input time, not one render frame behind

## Look speed that keeps a turn equally long on the screen at the current zoom (1.0 from the hip).
func zoom_speed() -> float:
	var base := deg_to_rad(float(_settings.get_value(&"fov")) * 0.5)
	return tan(base * _zoom) / tan(base)

## Camera rotation from the current look + recoil + cached shake/roll. Called after every mouse motion and each frame.
func _apply_rotation() -> void:
	global_rotation = Vector3(pitch + _punch.x + _impact.x + _recoil_pitch + _shake_p + _flinch.x, yaw + _punch.y + _impact.y + _recoil_yaw + _shake_y + _flinch.y, _roll_total + _flinch.z)

## Visible recoil still on the camera, degrees (0 = back on the original aim point).
func recoil_residual_deg() -> float:
	return rad_to_deg(maxf(absf(_recoil_pitch + _punch.x), absf(_recoil_yaw + _punch.y)))

func punch(feel: WeaponFeel, n: int, scale: float) -> void:
	_omega = TAU * feel.cam_snap_freq
	var peak := Vector3(feel.cam_snap_pitch, feel.cam_snap_yaw * feel.shot_noise(n, 7), feel.cam_roll * feel.roll_sign(n))
	_punch_velocity += peak * deg_to_rad(scale) * _omega * exp(1.0)
	_back_goal = minf(_back_goal + feel.cam_push * scale, feel.cam_push * 1.6)

## Weight of a melee hit or a hazard kill: a short camera hit (deg) and FOV pop. Scaled by the motion settings, the
## view always returns to the original aim.
func impact(view_deg: Vector3, fov_deg: float, freq: float) -> void:
	var motion := float(_settings.get_value(&"motion_scale"))
	_impact_omega = TAU * freq
	var peak := view_deg * motion * float(_settings.get_value(&"shake_scale"))
	peak.z *= float(_settings.get_value(&"tilt_scale"))
	_impact_velocity += Vector3(deg_to_rad(peak.x), deg_to_rad(peak.y), deg_to_rad(peak.z)) * _impact_omega * exp(1.0)
	if _death_t < 0.0:
		camera.fov = clampf(camera.fov + fov_deg * motion * float(_settings.get_value(&"fov_kick_scale")), 5.0, 150.0)

## `climb` > 0: the view sinks only this fast for `hold` seconds, so that the next shot lifts it further.
func kick(pitch_deg: float, yaw_deg: float, recovery: float, climb := 0.0, hold := 0.0) -> void:
	_kick_pitch += deg_to_rad(pitch_deg)
	_kick_yaw += deg_to_rad(yaw_deg)
	_recovery = recovery
	_climb = climb
	_climb_t = hold if climb > 0.0 else 0.0

## False when a scripted or remote command stream dictates the view (mouse and stick must not move it).
func _local_look() -> bool:
	var src := InputSource.source_of(player)
	return src == null or not src.drives_look

## Place the rig from a command instead of the render loop (remote or scripted players): exact view, no recoil or bob.
func sync_aim(pos: Vector3, new_yaw: float, new_pitch: float) -> void:
	yaw = new_yaw
	pitch = new_pitch
	global_position = pos
	global_rotation = Vector3(pitch, yaw, 0.0)

func set_ads(on: bool, fov_scale: float) -> void:
	ads = on
	_fov_scale = fov_scale if on else 1.0

func _process(delta: float) -> void:
	var xf := player.get_global_transform_interpolated()
	var fx := float(_settings.get_value(&"motion_scale"))
	var bobfx := fx * float(_settings.get_value(&"bob_scale"))
	var tiltfx := fx * float(_settings.get_value(&"tilt_scale"))
	var eye := locomotion.eye_height + _camera_offset_y(delta) * bobfx
	if _death_t >= 0.0:
		eye = _death_step(delta, _death_eye0)
	else:
		_pad_look(delta)
	global_position = xf.origin + Vector3(0.0, eye, 0.0) + net_offset
	_flinch *= exp(-_flinch_rec * delta)
	var held := minf(_climb_t, delta)
	_climb_t -= held
	var sink := exp(-_climb * held - _recovery * (delta - held))
	_kick_pitch *= sink
	_kick_yaw *= sink
	var rise := 1.0 - exp(-KICK_RISE * delta)
	_recoil_pitch = lerpf(_recoil_pitch, _kick_pitch, rise)
	_recoil_yaw = lerpf(_recoil_yaw, _kick_yaw, rise)
	if _death_t < 0.0:
		_roll_fx = lerpf(_roll_fx, locomotion.roll_target * tiltfx, 1.0 - exp(-9.0 * delta))
		if not pad_look or pad_steering:
			assist.apply_pull(delta)
	# Exact critically damped response keeps the peak independent of frame rate.
	var decay := exp(-_omega * delta)
	var travel := (_punch_velocity + _punch * _omega) * delta
	_punch = (_punch + travel) * decay
	_punch_velocity = (_punch_velocity - travel * _omega) * decay
	var fade := exp(-_impact_omega * delta)
	var swing := (_impact_velocity + _impact * _impact_omega) * delta
	_impact = (_impact + swing) * fade
	_impact_velocity = (_impact_velocity - swing * _impact_omega) * fade
	var roll := _roll_fx + _punch.z * tiltfx + _impact.z + _lean_roll(delta) * tiltfx
	var sp := 0.0
	var sy := 0.0
	if _trauma > 0.001:
		_shake_t += delta * 38.0
		var amt := _trauma * _trauma * float(_settings.get_value(&"motion_scale")) * float(_settings.get_value(&"shake_scale"))
		roll += sin(_shake_t * 1.3) * SHAKE_ROLL * amt
		global_position += Vector3(sin(_shake_t * 1.7), cos(_shake_t * 2.1), 0.0) * SHAKE_OFFSET * amt
		sp = sin(_shake_t * 2.3) * SHAKE_AIM * amt
		sy = cos(_shake_t * 1.9) * SHAKE_AIM * amt
		_trauma = maxf(0.0, _trauma - delta * 2.6)
	_back_goal *= exp(-BACK_SETTLE * delta)
	_back = lerpf(_back, _back_goal, 1.0 - exp(-BACK_RISE * delta))
	global_position += Basis.from_euler(Vector3(pitch, yaw, 0.0)).z * _back
	_shake_p = sp
	_shake_y = sy
	_roll_total = roll
	_apply_rotation()
	_zoom = lerpf(_zoom, _fov_scale, 1.0 - exp(-16.0 * delta))
	var target_fov := (float(_settings.get_value(&"fov")) + _speed_fov(delta)) * _fov_scale
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-16.0 * delta))

## A short roll of the view and back (deg, right shoulder down is positive). Rolls about the aim axis: the shot stays where it was.
func lean(deg: float, up: float, back: float) -> void:
	if _leans.size() < 6 and _death_t < 0.0:
		_leans.append(Vector4(0.0, deg, up, back))

func _lean_roll(delta: float) -> float:
	if _leans.is_empty():
		return 0.0
	var sum := 0.0
	for i in range(_leans.size() - 1, -1, -1):
		var l := _leans[i]
		l.x += delta
		if l.x >= l.z + l.w:
			_leans.remove_at(i)
			continue
		_leans[i] = l
		sum += l.y * (1.0 - pow(1.0 - l.x / l.z, 3.0) if l.x < l.z else 1.0 - smoothstep(0.0, 1.0, (l.x - l.z) / l.w))
	return deg_to_rad(-clampf(sum, -LEAN_MOST, LEAN_MOST))

## Screen shake: trauma 0..1 (additive), scaled at use by the motion_scale setting; decays on its own.
func add_shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)

## Vertical camera offset (m, before the motion-effects scale): head bob while moving on the ground + landing dip spring.
func _camera_offset_y(delta: float) -> float:
	var t := locomotion.tuning
	var h := Vector2(player.velocity.x, player.velocity.z).length()
	var grounded := player.is_on_floor() and not locomotion.is_rolling() and locomotion.state != Locomotion.State.SLIDE and not locomotion.is_grappling()
	var want := clampf(h / t.sprint_speed, 0.0, 1.2) if grounded else 0.0
	_bob_amp = lerpf(_bob_amp, want, 1.0 - exp(-8.0 * delta))
	var phase := locomotion.step_phase - locomotion.step_delta * (1.0 - Engine.get_physics_interpolation_fraction())
	# Exact spring step keeps landing depth independent of the render rate.
	var decay := exp(-DIP_OMEGA * delta)
	var travel := (_dip_vel + _dip * DIP_OMEGA) * delta
	_dip = (_dip + travel) * decay
	_dip_vel = (_dip_vel - DIP_OMEGA * travel) * decay
	_roll_dip = lerpf(_roll_dip, locomotion.roll_weight * 0.26, 1.0 - exp(-27.0 * delta))
	return -cos(phase * TAU) * t.bob_amount * _bob_amp * (0.5 if ads else 1.0) + _dip - _roll_dip

## Extra FOV (degrees) growing with horizontal speed above sprint; setting speed_fov (default on).
func _speed_fov(delta: float) -> float:
	var t := locomotion.tuning
	var want := 0.0
	if _settings.get_value(&"speed_fov") == true:
		var h := Vector2(player.velocity.x, player.velocity.z).length()
		# In the air the view keeps opening above the running cap, up to the swing cap.
		var most := t.air_fov_limit if not player.is_on_floor() else 1.0
		want = t.speed_fov_deg * clampf((h - t.walk_speed) / (t.soft_cap_speed - t.walk_speed), 0.0, most) * float(_settings.get_value(&"motion_scale")) * float(_settings.get_value(&"fov_kick_scale"))
	var response := 12.0 if want > _fov_kick else 7.0
	_fov_kick = lerpf(_fov_kick, want, 1.0 - exp(-response * delta))
	return _fov_kick

# ---------------------------------------------------------------- gamepad look

func _setting_or(key: StringName, fallback: Variant) -> Variant:
	var v: Variant = _settings.get_value(key)
	return fallback if v == null else v

## Right-stick look (actions look_left/right/up/down, added by the input map; skipped if missing). Per rendered frame like the
## mouse, rate-based (deg/s), with ADS / aim-assist friction scaling. Any stick input marks the gamepad as the look device.
func _pad_look(delta: float) -> void:
	pad_steering = false
	if not (InputMap.has_action(&"look_left") and InputMap.has_action(&"look_right") and InputMap.has_action(&"look_up") and InputMap.has_action(&"look_down")):
		return
	if not ToggleState.input_live() or not _local_look():
		return
	var t := locomotion.tuning
	var direct := int(_setting_or(&"pad_curve_mode", 0)) == 1
	var deadzone := float(_setting_or(&"pad_deadzone", t.pad_deadzone))
	# Input.get_vector removes the radial deadzone and maps its rim to unit length.
	# In Linear mode this is already the complete response, including diagonals.
	var raw := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", deadzone)
	if raw == Vector2.ZERO or (not direct and raw.length_squared() < 0.000001):
		_edge_t = 0.0
		return
	if not pad_look:
		assist.reset()
	pad_look = true
	pad_steering = true
	var v := raw
	if direct:
		_edge_t = 0.0
	else:
		_edge_t = _edge_t + delta if raw.length() > 0.95 else 0.0
		var boost := lerpf(1.0, t.pad_edge_boost, clampf(_edge_t / maxf(t.pad_edge_time, 0.01), 0.0, 1.0))
		v = LookMath.pad_response(raw, t.pad_curve) * boost
	var s := float(_setting_or(&"pad_sensitivity", 1.0))
	if ads:
		s *= float(_setting_or(&"pad_ads_sensitivity", 0.8)) * ADS_EVEN
		if scope_sens != 1.0:
			s *= float(_setting_or(&"pad_scope_sensitivity", 1.0))
	s *= zoom_speed() * assist.sens_scale
	var inv := -1.0 if _settings.get_value(&"invert_y") else 1.0
	yaw -= deg_to_rad(t.pad_yaw_deg) * v.x * s * delta
	pitch = clampf(pitch - deg_to_rad(t.pad_pitch_deg) * v.y * s * inv * delta, -PITCH_LIMIT, PITCH_LIMIT)

# ---------------------------------------------------------------- damage flinch + death fall

func hit_flinch(amount: float, info: Dictionary, t: HealthTuning) -> void:
	if _death_t >= 0.0 or amount <= 0.0:
		return
	var src: Variant = LookMath.damage_source(info, global_position)
	var local := Vector3.ZERO
	if src is Vector3:
		local = (global_basis.inverse() * ((src as Vector3) - global_position)).normalized()
	var hit := LookMath.flinch_for(amount, local, t) * float(_settings.get_value(&"motion_scale"))
	hit.z *= float(_settings.get_value(&"tilt_scale"))
	var limit := Vector3.ONE * deg_to_rad(t.flinch_max_deg)
	_flinch = (_flinch + hit).clamp(-limit, limit)
	_flinch_rec = t.flinch_recovery
	add_shake(t.flinch_shake * clampf(amount / maxf(t.flinch_ref_damage, 0.01), 0.2, 2.0))

## Death fall: input stops, the camera drops to the floor and rolls onto its side over death_cam_time.
func start_death(t: HealthTuning) -> void:
	if _death_t >= 0.0:
		return
	_death = t
	_death_t = 0.0
	_death_eye0 = locomotion.eye_height
	_death_pitch0 = pitch
	_death_roll0 = _roll_fx
	var motion := float(_settings.get_value(&"motion_scale"))
	_death_pitch_end = lerpf(pitch, deg_to_rad(t.death_cam_pitch_deg), motion)
	var tilt := motion * float(_settings.get_value(&"tilt_scale"))
	_death_roll_end = deg_to_rad(t.death_cam_roll_deg) * tilt * (-1.0 if _flinch.z > 0.0 else 1.0)
	set_ads(false, 1.0)
	add_shake(0.3)

func end_death() -> void:
	death_pace = 1.0
	if _death_t < 0.0:
		return
	pitch = _death_pitch0
	reset_traversal()
	_death_t = -1.0
	_death = null

func reset_traversal() -> void:
	_leans.clear()
	_edge_t = 0.0
	_bob_amp = 0.0
	_roll_dip = 0.0
	_dip = 0.0
	_dip_vel = 0.0
	_fov_kick = 0.0
	_roll_fx = 0.0
	_roll_total = 0.0
	_trauma = 0.0
	_back = 0.0
	_back_goal = 0.0
	_shake_p = 0.0
	_shake_y = 0.0
	_flinch = Vector3.ZERO
	_impact = Vector3.ZERO
	_impact_velocity = Vector3.ZERO
	assist.reset()

func is_dying() -> bool:
	return _death_t >= 0.0

func _death_step(delta: float, eye: float) -> float:
	_death_t += delta * death_pace
	var c := LookMath.death_curve(_death_t, _death.death_cam_time)
	pitch = lerpf(_death_pitch0, _death_pitch_end, c.y)
	_roll_fx = lerpf(_death_roll0, _death_roll_end, c.y)
	return lerpf(eye, _death.death_cam_height, c.x)
