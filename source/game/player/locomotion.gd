class_name Locomotion
extends Node
## Locomotion state owner: ground/air/crouch/sprint/slide/wallrun/mantle. Pure math lives in static funcs here and in
## MovementMath (headless-testable); space queries in MovementProbe. Camera effects read the public fields below.

const RADIUS := 0.35  ## capsule radius (player.tscn)

enum State { GROUND, AIR, CROUCH, SPRINT, SLIDE, WALLRUN, MANTLE, ROLL }

const ROLL_COOLDOWN := 6.0
const ROLL_TIME := 0.4
var _roll_speed := 0.0
var roll_cooldown := 0.0
var roll_weight := 0.0
var _roll_elapsed := ROLL_TIME
var _roll_dir := Vector3.ZERO
var _roll_side := 1.0

@export var tuning: MovementTuning
var state: State = State.GROUND
var crouching := false
var eye_height := 1.65  ## smoothed; CameraRig reads this
var roll_target := 0.0  ## radians, camera roll wanted by the state (+ = tilt left); CameraRig smooths and scales it
var air_jumps_left := 1
var _height := 1.8
var _coyote := 0.0
var _buffer := 0.0
var _was_air := false
var _pre_vy := 0.0
var _air_time := 0.0
var _crouch_prev := false
var _jump_prev := false
# slide
var _sliding := false
var _slide_t := 0.0
var _slide_cd := 0.0
var _boost_contact := false
# wallrun
var _wallrunning := false
var _wall_t := 0.0
var _wall_n := Vector3.ZERO
var _wall_id := 0
var _wall_side := 0.0
var _wall_lost := 0.0
var _wall_lock_id := 0
var _wall_lock_t := 0.0
var _wall_coyote := 0.0
var _wall_n_last := Vector3.ZERO
# mantle
var _mantling := false
var _mantle_t := 0.0
var _mantle_dur := 0.3
var _mantle_start := Vector3.ZERO
var _mantle_end := Vector3.ZERO
var _mantle_exit := Vector3.ZERO
var _mantle_cd := 0.0
var _crouch_suppress := false   ## after a slide ends: stand (ignore crouch input) until it is released / unlatched
var jump_kind := &"ground"      ## kind of the last jump (ground/air/wall) for sound
var grapple: Grapple
var _yaw := 0.0

var step_phase := 0.0    ## fraction of the stride already travelled
var step_delta := 0.0    ## fraction covered in the last physics tick

signal footstep
signal jumped
signal landed(impact_speed: float)
signal slide_started
signal roll_started
signal wallrun_started
signal mantled

var muted := false   ## true while the net layer resimulates commands: movement runs, cosmetic signals stay quiet

func is_grappling() -> bool: return grapple != null and grapple.is_attached()
func is_sliding() -> bool: return _sliding
func is_rolling() -> bool: return _roll_elapsed < ROLL_TIME
func is_wallrunning() -> bool: return _wallrunning
func is_mantling() -> bool: return _mantling
func wallrun_time() -> float: return _wall_t if _wallrunning else 0.0
func slide_time() -> float: return _slide_t if _sliding else 0.0
func wall_side() -> float: return _wall_side if _wallrunning else 0.0
func slide_boost_ready() -> bool: return _slide_cd <= 0.0 and not _boost_contact

## Resolved (hold or toggle) state of a toggleable action, straight from the command source.
static func _resolve(body: Node, action: StringName) -> bool:
	var src := InputSource.source_of(body)
	var c := InputSource.cmd_of(body)
	return src.resolve_now(action, c) if src != null else c.held(InputSource.bit_of(action))

static func _unlatch_crouch(body: Node) -> void:
	var src := InputSource.source_of(body)
	if src != null:
		src.unlatch(&"crouch")

# --- pure math -------------------------------------------------------------

static func apply_friction(vel: Vector3, t: MovementTuning, dt: float) -> Vector3:
	var h := Vector3(vel.x, 0.0, vel.z)
	var speed := h.length()
	if speed < 0.001:
		return Vector3(0.0, vel.y, 0.0)
	var drop := maxf(speed, t.stop_speed) * t.friction * dt
	var scale := maxf(speed - drop, 0.0) / speed
	return Vector3(vel.x * scale, vel.y, vel.z * scale)

static func accelerate(vel: Vector3, wish_dir: Vector3, wish_speed: float, accel: float, dt: float) -> Vector3:
	var add := wish_speed - vel.dot(wish_dir)
	if add <= 0.0:
		return vel
	return vel + wish_dir * minf(accel * dt, add)

## Air movement: Quake-style strafe acceleration plus steering that rotates velocity toward the wish direction
## (speed preserved). Strafing gain is capped at t.air_speed_limit; speed already above it (slides later) is kept.
static func air_move(vel: Vector3, wish_dir: Vector3, wish_speed: float, t: MovementTuning, dt: float) -> Vector3:
	if wish_dir == Vector3.ZERO or wish_speed <= 0.0:
		return vel
	var h := Vector3(vel.x, 0.0, vel.z)
	var prev := h.length()
	if prev > 0.5:
		var ang := h.signed_angle_to(wish_dir, Vector3.UP)
		if absf(ang) < deg_to_rad(110.0):
			h = h.rotated(Vector3.UP, clampf(ang, -t.air_steer_rate * dt, t.air_steer_rate * dt))
	h = accelerate(h, wish_dir, wish_speed, t.air_accel, dt)
	var limit := maxf(prev, t.air_speed_limit)
	if h.length() > limit:
		h = h.normalized() * limit
	return Vector3(h.x, vel.y, h.z)

## One simulation step of velocity (before move_and_slide). `on_floor` also means "may jump now" (coyote time).
static func step_velocity(vel: Vector3, on_floor: bool, wish_dir: Vector3, wish_speed: float, jump: bool, t: MovementTuning, dt: float) -> Vector3:
	var v := vel
	if on_floor:
		if jump:
			v.y = t.jump_velocity
			v = air_move(v, wish_dir, wish_speed, t, dt) # no friction on the hop frame: keeps momentum
		elif is_equal_approx(wish_speed, t.sprint_speed) and v.dot(wish_dir) > wish_speed:
			# Carry speed through a landing or slide exit. Braking and reversals keep full friction.
			var h := MovementMath.horizontal(v)
			var speed := wish_speed + (h.length() - wish_speed) * exp(-t.sprint_carry_drag * dt)
			var turn := t.air_steer_rate * dt
			h = h.rotated(Vector3.UP, clampf(h.signed_angle_to(wish_dir, Vector3.UP), -turn, turn))
			v = h.normalized() * speed + Vector3.UP * v.y
		else:
			v = apply_friction(v, t, dt)
			v = accelerate(v, wish_dir, wish_speed, t.ground_accel, dt)
	else:
		v.y = maxf(v.y - t.gravity * dt, -t.max_fall_speed)
		v = air_move(v, wish_dir, wish_speed, t, dt)
	return v

static func target_speed(t: MovementTuning, sprint: bool, crouch: bool) -> float:
	if crouch:
		return t.crouch_speed
	return t.sprint_speed if sprint else t.walk_speed

## The winch can contribute one jump impulse over its rated speed. Never take
## speed away from a fast swing, or keep adding lift by tapping a nearby anchor.
static func rope_jump_speed(vertical: float, t: MovementTuning) -> float:
	var rise := maxf(vertical, 0.0)
	return rise + clampf(t.reel_max_speed + t.grapple_jump_boost - rise, 0.0, t.grapple_jump_boost)

# --- node ------------------------------------------------------------------

func _ready() -> void:
	if tuning == null:
		tuning = load("res://game/data/default_movement.tres")
	_height = tuning.stand_height
	eye_height = tuning.stand_eye
	air_jumps_left = tuning.air_jumps

func rebase(shift: Vector3) -> void:
	if _mantling:
		_mantle_start -= shift
		_mantle_end -= shift

## Discard old-space contacts, paths and buffered inputs on teleport. Cooldowns
## belong to the run, so _slide_cd and _mantle_cd keep their remaining time.
func reset_traversal() -> void:
	state = State.GROUND
	_roll_elapsed = ROLL_TIME
	roll_weight = 0.0
	step_phase = 0.0
	step_delta = 0.0
	_sliding = false
	_wallrunning = false
	_mantling = false
	_slide_t = 0.0
	_wall_t = 0.0
	_wall_side = 0.0
	_wall_lock_id = 0
	_wall_lock_t = 0.0
	_wall_lost = 0.0
	_wall_coyote = 0.0
	_coyote = 0.0
	_buffer = 0.0
	_air_time = 0.0
	_was_air = false
	_pre_vy = 0.0
	_boost_contact = false
	air_jumps_left = tuning.air_jumps
	roll_target = 0.0
	_unlatch_crouch(get_parent())
	crouching = false
	_crouch_suppress = false
	_crouch_prev = _resolve(get_parent(), &"crouch")
	_jump_prev = InputSource.cmd_of(get_parent()).held(InputCmd.B.JUMP)
	_height = tuning.stand_height
	eye_height = tuning.stand_eye

func physics_tick(body: CharacterBody3D, yaw: float, dt: float) -> void:
	step_delta = 0.0
	var t := tuning
	var cmd := InputSource.cmd_of(body)
	var input := cmd.move
	var basis_y := Basis(Vector3.UP, yaw)
	var wish := basis_y * Vector3(input.x, 0.0, input.y)
	var wish_dir := wish.normalized() if wish.length() > 0.001 else Vector3.ZERO
	var facing := basis_y * Vector3.FORWARD
	var on_floor := body.is_on_floor()
	var jump_down := cmd.held(InputCmd.B.JUMP)
	var jump_edge := jump_down and not _jump_prev   # own edge detect: independent of physics/idle frame timing
	_jump_prev = jump_down
	_yaw = yaw
	var roped := false
	var rope_jump := false
	if grapple != null:
		grapple.physics_tick(body, dt, not is_rolling())
		roped = grapple.is_attached()
		if roped and jump_edge:
			# A slack line releases normally. Only a loaded cable provides a free
			# dismount, otherwise the usual air jump rules apply.
			var loaded := grapple.taut
			grapple.detach(&"jump")
			roped = false
			if not on_floor and loaded:
				rope_jump = true
				_buffer = 0.0
				_coyote = 0.0
				jump_edge = false   # the rope jump replaces the air jump
	var crouch_now := _resolve(body, &"crouch")
	var crouch_edge := crouch_now and not _crouch_prev
	_crouch_prev = crouch_now
	_tick_timers(dt, on_floor)

	var landing := on_floor and _was_air
	if landing and _pre_vy < -t.landing_min_speed:
		if not muted: landed.emit(-_pre_vy)
	_was_air = not on_floor
	if on_floor:
		air_jumps_left = t.air_jumps
		_wall_lock_id = 0
		_wall_lock_t = 0.0
		_wall_coyote = 0.0

	_update_crouch(body, dt)
	# Release and dash may arrive in the same sample. End the slide before
	# considering that edge so the player does not have to press twice.
	if _sliding and not crouch_now:
		_end_slide()
	if on_floor and roll_cooldown <= 0.0 and not _sliding and not _wallrunning and not _mantling \
			and (grapple == null or not grapple.is_active()) and cmd.live and cmd.pressed(InputCmd.B.ROLL):
		_roll_dir = wish_dir if wish_dir != Vector3.ZERO else facing
		var desired := target_speed(t, cmd.held(InputCmd.B.SPRINT), crouching) * minf(input.length(), 1.0)
		_roll_speed = minf(t.roll_carry_limit, maxf(desired, body.velocity.dot(_roll_dir)))
		_roll_side = -1.0 if input.x < 0.0 else 1.0
		_roll_elapsed = 0.0
		roll_cooldown = ROLL_COOLDOWN
		_buffer = 0.0
		_coyote = 0.0
		if not muted: roll_started.emit()
	if is_rolling():
		_tick_roll(body, wish_dir, dt)
		_finish(body, input)
		return
	if _mantling:
		_tick_mantle(body, dt)
		_finish(body, input)
		return

	# --- mantle / vault trigger: forward + (jump or airborne) into a ledge
	# A fast swing brushes past beams and corners. Grabbing them there would be a dead stop.
	var swinging := roped and MovementMath.hspeed(body.velocity) > t.swing_speed_ref
	if not rope_jump and not swinging and _mantle_cd <= 0.0 and input.y < -0.3 and (jump_edge or _buffer > 0.0 or not on_floor):
		var ledge := MovementProbe.find_ledge(body.get_world_3d().direct_space_state, body.global_position, facing, RADIUS, t)
		if not ledge.is_empty():
			if roped:
				grapple.detach(&"mantle")
				roped = false
			_start_mantle(body, ledge, facing)
			_tick_mantle(body, dt)
			_finish(body, input)
			return

	var v := body.velocity
	if grapple != null:
		v = grapple.launch_velocity(v)
	if rope_jump:
		v.y = rope_jump_speed(v.y, t)
		jump_kind = &"air"
		if not muted: jumped.emit()
	var space := body.get_world_3d().direct_space_state
	var chest := body.global_position + Vector3(0.0, 0.9, 0.0)
	var handled := false   # velocity already decided by a wall action this tick

	# --- wallrun / walljump
	if _wallrunning:
		var w := MovementProbe.probe_wall(space, chest, _wall_n, RADIUS, t)
		if on_floor:
			_end_wallrun(false)
		elif jump_edge:
			v = _walljump(v, _wall_n)
			handled = true
		elif crouch_edge or MovementMath.hspeed(v) < t.wallrun_min_speed * 0.6:
			_end_wallrun(true)
			v += _wall_n * t.wallrun_end_push
		elif w.is_empty():
			_wall_lost += dt
			if _wall_lost > t.wallrun_contact_grace:
				_end_wallrun(true)
		else:
			_wall_lost = 0.0
			_wall_n = w["normal"]
			_wall_id = (w["collider"] as Object).get_instance_id()
		if _wallrunning and not handled:
			_wall_t += dt
			if _wall_t >= t.wallrun_max_time:
				_end_wallrun(true)
				v += _wall_n * t.wallrun_end_push
			else:
				v = MovementMath.wallrun_step(v, _wall_n, _wall_t, t, dt)
				handled = true
	elif not on_floor and not rope_jump:
		if jump_edge and _wall_coyote > 0.0 and not roped:
			v = _walljump(v, _wall_n_last)
			handled = true
		elif input.y < -0.1 and not _sliding and not roped and MovementMath.hspeed(v) >= t.wallrun_min_speed and not body.test_move(body.global_transform, Vector3.DOWN * 0.6):
			var w := MovementProbe.find_wall(space, chest, v, RADIUS, t)
			if not w.is_empty():
				var id := (w["collider"] as Object).get_instance_id()
				if not _wall_locked(id, w["normal"]) and MovementMath.wallrun_heading_ok(v, w["normal"], t):
					_start_wallrun(w, id)
					if jump_edge:
						v = _walljump(v, _wall_n)
					else:
						v.y = maxf(v.y, 0.0)   # the wall catches a fall
						v = MovementMath.wallrun_step(v, _wall_n, 0.0, t, dt)
					handled = true

	var sprint := cmd.held(InputCmd.B.SPRINT) and input.length() > 0.1 and not crouching
	var speed := target_speed(t, sprint, crouching) * minf(input.length(), 1.0)

	if roped:
		# rope: air physics (no ground friction / slide), steering allowed, then the rope constraint + reel
		_sliding = false
		v = step_velocity(v, false, wish_dir, speed, false, t, dt)
		update_jump_timers(false, false, false, false, dt)
		var line := (grapple.body_center(body) - grapple.anchor).normalized()
		if grapple.taut:
			v = MovementMath.swing_pump(v, line, wish_dir, t, dt)
		v = grapple.apply(v, body, dt)
		if grapple.arrived(body, v, wish_dir):
			# Never hang below an edge the player wants to get over. A free beam is passed underneath.
			v.y = maxf(v.y, grapple.climb_speed(body, wish_dir, t.gravity))
			grapple.detach(&"arrive")
			roped = false
	elif not handled:
		# --- slide start: crouch edge while fast on the ground, or landing with crouch active
		if on_floor and not _sliding and (crouch_edge or (landing and crouch_now)) and MovementMath.hspeed(v) >= t.slide_min_speed:
			v = _start_slide(v)
		if _sliding:
			_slide_t += dt
			if not on_floor or not crouch_now or MovementMath.hspeed(v) < t.slide_end_speed or _slide_t > t.slide_max_time:
				_end_slide()
		var do_jump := update_jump_timers(on_floor, jump_edge, jump_down, not crouching or _sliding, dt)
		if do_jump:
			if _sliding:
				_sliding = false   # slide-hop: jump keeps the crouch state rules below
				_unlatch_crouch(body)   # stand up out of the slide-hop (toggle mode); hold mode follows the key
			v = step_velocity(v, true, wish_dir, speed, true, t, dt)
			jump_kind = &"ground"
			if not muted: jumped.emit()
		elif _sliding:
			v = MovementMath.slide_step(v, body.get_floor_normal(), wish_dir, _slide_t, t, dt)
		else:
			v = step_velocity(v, on_floor, wish_dir, speed, false, t, dt)
			if jump_edge and not on_floor and _coyote <= 0.0 and air_jumps_left > 0 and not _ground_near(body, dt):
				v = MovementMath.double_jump(v, wish_dir, t)
				air_jumps_left -= 1
				_buffer = 0.0
				jump_kind = &"air"
				if not muted: jumped.emit()
	else:
		update_jump_timers(false, false, false, false, dt)   # keep coyote/buffer decaying while a wall action owns the tick
	v = MovementMath.soft_cap(v, t, dt, t.grapple_soft_cap if (grapple != null and grapple.cap_active()) else -1.0)
	body.velocity = v
	_pre_vy = v.y
	var before := body.global_position
	body.move_and_slide()
	if not roped:
		unhang(body, v, before, dt)
	LooseProp.brush(body, v)
	if roped and grapple != null:
		grapple.post_move(body)
	_finish(body, input)
	if state in [State.GROUND, State.SPRINT, State.CROUCH, State.WALLRUN] and not roped:
		_step(MovementMath.hspeed(body.get_position_delta()))

## Pressed into a corner of two walls, the solver may use up its slides without any travel: the body hangs in the air while its fall speed
## grows (seen at the gatehouse of the zombie map, held 3 s). One step off the walls and the fall goes on. Call after move_and_slide().
static func unhang(body: CharacterBody3D, v: Vector3, before: Vector3, dt: float) -> void:
	if v.y > -1.0 or body.is_on_floor() or body.global_position.distance_squared_to(before) > 0.000001:
		return
	var off := Vector3.ZERO
	for i in body.get_slide_collision_count():
		off += MovementMath.horizontal(body.get_slide_collision(i).get_normal())
	body.move_and_collide(off.limit_length(1.0) * 0.004)
	body.move_and_collide(Vector3.DOWN * -v.y * dt)

## Travel, not desired speed, drives both the camera and footstep contact.
func _step(distance: float) -> void:
	var stride := tuning.step_walk
	if state == State.SPRINT or state == State.WALLRUN:
		stride = tuning.step_sprint
	elif state == State.CROUCH:
		stride = tuning.step_crouch
	step_delta = clampf(distance / maxf(stride, 0.1), 0.0, 1.0)
	step_phase += step_delta
	if step_phase >= 1.0:
		step_phase -= 1.0
		if not muted: footstep.emit()

func _tick_timers(dt: float, on_floor: bool) -> void:
	roll_cooldown = maxf(0.0, roll_cooldown - dt)
	if roll_cooldown < 0.00001:
		roll_cooldown = 0.0
	_slide_cd = maxf(0.0, _slide_cd - dt)
	_wall_lock_t = maxf(0.0, _wall_lock_t - dt)
	_wall_coyote = maxf(0.0, _wall_coyote - dt)
	_mantle_cd = maxf(0.0, _mantle_cd - dt)
	_air_time = 0.0 if on_floor else _air_time + dt
	if _air_time > 0.2:
		_boost_contact = false   # boost is once per ground contact

func _finish(body: CharacterBody3D, input: Vector2) -> void:
	var t := tuning
	var cmd := InputSource.cmd_of(body)
	roll_target = 0.0
	if is_rolling():
		roll_target = -_roll_side * deg_to_rad(11.0) * roll_weight
	elif _wallrunning:
		roll_target = _wall_side * deg_to_rad(t.wallrun_tilt_deg)
	elif is_grappling():
		var right := Basis(Vector3.UP, _yaw) * Vector3.RIGHT
		roll_target = -clampf(body.velocity.dot(right) / 14.0, -1.0, 1.0) * deg_to_rad(t.grapple_roll_deg)
	elif _sliding:
		roll_target = -input.x * deg_to_rad(t.slide_roll_deg)
	var on_floor := body.is_on_floor()
	if is_rolling():
		state = State.ROLL
	elif _mantling:
		state = State.MANTLE
	elif _wallrunning:
		state = State.WALLRUN
	elif not on_floor:
		state = State.AIR
	elif _sliding:
		state = State.SLIDE
	elif crouching:
		state = State.CROUCH
	elif cmd.held(InputCmd.B.SPRINT) and input.length() > 0.1 and MovementMath.hspeed(body.velocity) > 0.5:
		state = State.SPRINT
	else:
		state = State.GROUND

## Integrate a cosine speed curve. Its final speed matches the inherited momentum.
static func roll_travel(t: MovementTuning, speed: float, phase: float) -> float:
	var travel := t.roll_distance + speed * ROLL_TIME * t.roll_carry
	return travel * phase + (travel - speed * ROLL_TIME) * sin(PI * phase) / PI

## The usual capsule sweep and floor snap handle walls, slopes and open edges.
func _tick_roll(body: CharacterBody3D, wish_dir: Vector3, dt: float) -> void:
	var a := _roll_elapsed / ROLL_TIME
	_roll_elapsed = minf(ROLL_TIME, _roll_elapsed + dt)
	var b := _roll_elapsed / ROLL_TIME
	var distance := roll_travel(tuning, _roll_speed, b) - roll_travel(tuning, _roll_speed, a)
	body.velocity = _roll_dir * distance / dt
	_pre_vy = 0.0
	body.move_and_slide()
	var blocked := body.is_on_wall() and body.get_wall_normal().dot(_roll_dir) < -0.5
	if blocked or not body.is_on_floor() or ROLL_TIME - _roll_elapsed < 0.00001:
		_roll_elapsed = ROLL_TIME
		roll_weight = 0.0
		# No free launch off a ledge or extra coasting on a neutral stick.
		var exit_speed := _roll_speed if body.is_on_floor() else minf(_roll_speed, tuning.walk_speed)
		var carry := _roll_dir * exit_speed * maxf(0.0, wish_dir.dot(_roll_dir))
		# A glancing impact retains only the tangential component of inherited
		# speed. Never carry the accelerated dash impulse into the next state.
		if blocked:
			var wall := MovementMath.horizontal(body.get_wall_normal()).normalized()
			carry = carry.slide(wall) if not wall.is_zero_approx() else Vector3.ZERO
		body.velocity = carry
	else:
		roll_weight = sin(PI * b) ** 2

# --- slide ---------------------------------------------------------------------

func _start_slide(v: Vector3) -> Vector3:
	_sliding = true
	_slide_t = 0.0
	if slide_boost_ready():
		v = MovementMath.apply_slide_boost(v, tuning)
		_boost_contact = true
		_slide_cd = tuning.slide_cooldown
	if not muted: slide_started.emit()
	return v

## Every slide end except a slide-jump: stand up automatically (when headroom allows) even with toggle crouch on.
func _end_slide() -> void:
	_sliding = false
	_crouch_suppress = true
	_unlatch_crouch(get_parent())

func _on_grapple_attached() -> void:
	air_jumps_left = tuning.air_jumps   # every swing gives the air jump back
	if _sliding:
		_end_slide()
	if _wallrunning:
		_end_wallrun(true)
	_buffer = 0.0
	_coyote = 0.0
	_wall_coyote = 0.0
	_mantling = false

# --- wallrun -------------------------------------------------------------------

func _wall_locked(id: int, normal: Vector3) -> bool:
	if _wall_lock_t <= 0.0:
		return false
	# Reconciled snapshots carry the normal, never process-local collider IDs.
	if _wall_lock_id == -1:
		return normal.dot(_wall_n_last) >= tuning.wallrun_match_cos
	return _wall_lock_id == id

func _start_wallrun(w: Dictionary, id: int) -> void:
	_wallrunning = true
	_wall_t = 0.0
	_wall_lost = 0.0
	_wall_n = w["normal"]
	_wall_id = id
	_wall_side = w["side"]
	air_jumps_left = tuning.air_jumps   # wallrun refreshes the double jump
	if _sliding:
		_end_slide()
	if not muted: wallrun_started.emit()

func _end_wallrun(lock: bool) -> void:
	if not _wallrunning:
		return
	_wallrunning = false
	_wall_coyote = tuning.wall_coyote if lock else 0.0
	_wall_n_last = _wall_n
	if lock:
		_wall_lock_id = _wall_id if _wall_id != 0 else -1
		_wall_lock_t = tuning.wallrun_same_wall_lock

func _walljump(v: Vector3, n: Vector3) -> Vector3:
	var out := MovementMath.walljump(v, n, tuning)
	_wallrunning = false
	_wall_coyote = 0.0
	_wall_lock_id = _wall_id if _wall_id != 0 else -1
	_wall_lock_t = tuning.walljump_lock
	_wall_n_last = n
	air_jumps_left = tuning.air_jumps
	_buffer = 0.0
	_coyote = 0.0
	jump_kind = &"wall"
	if not muted: jumped.emit()
	return out

# --- mantle / vault -------------------------------------------------------------

func _start_mantle(body: CharacterBody3D, ledge: Dictionary, facing: Vector3) -> void:
	var t := tuning
	var vault: bool = ledge["kind"] == MovementMath.Ledge.VAULT
	var speed := MovementMath.hspeed(body.velocity)
	_mantling = true
	_mantle_t = 0.0
	_mantle_dur = t.vault_time if vault else t.mantle_time
	_mantle_start = body.global_position
	_mantle_end = ledge["end"]
	var exit_speed := maxf(speed, t.mantle_exit_speed) if vault else maxf(t.mantle_exit_speed, speed * 0.6)
	var f := Vector3(facing.x, 0.0, facing.z).normalized()
	_mantle_exit = f * exit_speed
	if _sliding:
		_end_slide()
	if _wallrunning:
		_end_wallrun(false)
	_buffer = 0.0
	_coyote = 0.0
	if not muted: mantled.emit()

func _tick_mantle(body: CharacterBody3D, dt: float) -> void:
	_mantle_t += dt
	var p := clampf(_mantle_t / _mantle_dur, 0.0, 1.0)
	body.global_position = MovementMath.mantle_path(_mantle_start, _mantle_end, p)
	body.velocity = Vector3.ZERO
	if p >= 1.0:
		_mantling = false
		_mantle_cd = tuning.mantle_cooldown
		body.velocity = _mantle_exit
		_pre_vy = 0.0
		_was_air = true

# --- crouch / jump timers ---------------------------------------------------------

## Reserve the press for a landing hop only if the floor can be reached before
## the buffer expires. A slow descent past a ledge must still allow an air jump.
func _ground_near(body: CharacterBody3D, dt: float) -> bool:
	if body.velocity.y > 0.0 or tuning.jump_buffer <= dt:
		return false
	var window := tuning.jump_buffer - dt
	var drop := (-body.velocity.y + 0.5 * tuning.gravity * window) * window
	return body.test_move(body.global_transform, Vector3.DOWN * minf(drop, 0.5))

func _update_crouch(body: CharacterBody3D, dt: float) -> void:
	var t := tuning
	var want := _resolve(body, &"crouch")
	if not want:
		_crouch_suppress = false
	# Releasing crouch and jumping together must skip ground friction this tick.
	if want and (_sliding or not _crouch_suppress):
		crouching = true
	elif crouching and _can_stand(body):
		crouching = false
	var target_h := t.crouch_height if crouching else t.stand_height
	var target_eye := t.slide_eye if _sliding and want else (t.crouch_eye if crouching else t.stand_eye)
	var k := 1.0 - exp(-t.crouch_blend_speed * dt)
	_height = lerpf(_height, target_h, k)
	eye_height = lerpf(eye_height, target_eye, k)
	apply_shape(body)

## Capsule height follows the smoothed crouch height.
func apply_shape(body: CharacterBody3D) -> void:
	var shape_node := body.get_node("CollisionShape3D") as CollisionShape3D
	var cap := shape_node.shape as CapsuleShape3D
	cap.height = _height
	shape_node.position.y = _height * 0.5

func _can_stand(body: CharacterBody3D) -> bool:
	var extra := tuning.stand_height - _height + 0.05
	return not body.test_move(body.global_transform, Vector3.UP * extra)

## Coyote time + jump buffering. Returns true on the tick a jump should start. Pure state on this node, testable headless.
func update_jump_timers(on_floor: bool, pressed_edge: bool, held: bool, can_jump: bool, dt: float) -> bool:
	_coyote = tuning.coyote_time if on_floor else maxf(0.0, _coyote - dt)
	_buffer = tuning.jump_buffer if pressed_edge else maxf(0.0, _buffer - dt)
	var wants := _buffer > 0.0 or (held and tuning.auto_bhop and on_floor)
	if wants and _coyote > 0.0 and can_jump:
		_coyote = 0.0
		_buffer = 0.0
		return true
	return false

# --- state export / import (prediction, replay) ------------------------------------
# Everything physics_tick keeps between ticks, except the body (position, velocity, floor) which the caller owns and the
# collider instance ids (_wall_id, _wall_lock_id): those are local to a process. A running wallrun re-probes its wall id on
# the next tick; a wall lock is carried by its timer only (a lock on another wall cannot be told apart after import).

const STATE_KEYS: Array[StringName] = [
	&"state", &"crouching", &"eye_height", &"air_jumps_left", &"_height", &"_coyote", &"_buffer", &"_was_air", &"_pre_vy",
	&"_air_time", &"_crouch_prev", &"_jump_prev", &"_sliding", &"_slide_t", &"_slide_cd", &"_boost_contact",
	&"_wallrunning", &"_wall_t", &"_wall_n", &"_wall_side", &"_wall_lost", &"_wall_lock_t", &"_wall_coyote", &"_wall_n_last",
	&"_mantling", &"_mantle_t", &"_mantle_dur", &"_mantle_start", &"_mantle_end", &"_mantle_exit", &"_mantle_cd",
	&"_crouch_suppress", &"jump_kind", &"roll_cooldown", &"roll_weight", &"_roll_elapsed", &"_roll_speed", &"_roll_dir", &"_roll_side",
	&"step_phase", &"step_delta", &"roll_target", &"_yaw",
]

func export_state() -> PackedByteArray:
	var d := {}
	for k in STATE_KEYS:
		d[k] = get(k)
	return var_to_bytes(d)

func import_state(b: PackedByteArray) -> void:
	var d: Variant = bytes_to_var(b)
	if not (d is Dictionary):
		return
	for k in STATE_KEYS:
		if (d as Dictionary).has(k):
			set(k, (d as Dictionary)[k])
	_wall_id = 0
	_wall_lock_id = -1 if _wall_lock_t > 0.0 else 0
