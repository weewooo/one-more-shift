class_name MovementMath
extends RefCounted
## Pure movement math for slide, double jump, wallrun, walljump, mantle classification and the soft speed cap.
## No node/physics access: everything here is headless-testable.

enum Ledge { NONE, VAULT, MANTLE }

static func horizontal(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

static func hspeed(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()

## Drag that grows with the excess above soft_cap_speed. Not a clamp: a huge excess decays fast, a small one slowly.
static func soft_cap(vel: Vector3, t: MovementTuning, dt: float, cap := -1.0) -> Vector3:
	var c := t.soft_cap_speed if cap <= 0.0 else maxf(cap, t.soft_cap_speed)
	var s := hspeed(vel)
	if s <= c:
		return vel
	var excess := s - c
	var new_s := c + excess * exp(-t.soft_cap_drag * (1.0 + excess / c) * dt)
	var k := new_s / s
	return Vector3(vel.x * k, vel.y, vel.z * k)

# --- slide -------------------------------------------------------------------

## Speed gained when a slide starts. Never lowers speed; never pushes it above slide_boost_max_speed.
static func slide_boost_speed(speed: float, t: MovementTuning) -> float:
	return maxf(speed, minf(speed + t.slide_boost, t.slide_boost_max_speed))

static func apply_slide_boost(vel: Vector3, t: MovementTuning) -> Vector3:
	var s := hspeed(vel)
	if s < 0.001:
		return vel
	var k := slide_boost_speed(s, t) / s
	return Vector3(vel.x * k, vel.y, vel.z * k)

static func slide_friction(slide_time: float, t: MovementTuning) -> float:
	var phase := clampf(slide_time / t.slide_friction_ramp, 0.0, 1.0)
	return lerpf(t.slide_friction_start, t.slide_friction_end, phase * phase)

## One slide step on the ground: low decaying friction, steer toward wish_dir, gravity along the slope
## (floor_normal) accelerates downhill / slows uphill. Returns the new velocity (vertical part untouched).
static func slide_step(vel: Vector3, floor_normal: Vector3, wish_dir: Vector3, slide_time: float, t: MovementTuning, dt: float) -> Vector3:
	var h := horizontal(vel)
	var speed := h.length()
	if speed > 0.001:
		h *= exp(-slide_friction(slide_time, t) * dt)
		if wish_dir != Vector3.ZERO and h.length() > 0.5:
			var ang := h.signed_angle_to(wish_dir, Vector3.UP)
			if absf(ang) < deg_to_rad(100.0):
				h = h.rotated(Vector3.UP, clampf(ang, -t.slide_steer_rate * dt, t.slide_steer_rate * dt))
	var n := floor_normal.normalized() if floor_normal.length() > 0.5 else Vector3.UP
	var g := Vector3(0.0, -t.gravity, 0.0)
	var along := g - n * g.dot(n)
	h += horizontal(along) * t.slide_slope_gain * dt
	return Vector3(h.x, vel.y, h.z)

# --- double jump -------------------------------------------------------------

## Air jump: vertical set to double_jump_velocity (never lower than the current upward speed), horizontal speed kept,
## direction turned toward wish_dir by double_jump_redirect (0 = keep heading, 1 = fully toward the wish).
static func double_jump(vel: Vector3, wish_dir: Vector3, t: MovementTuning) -> Vector3:
	var h := horizontal(vel)
	var s := h.length()
	if wish_dir != Vector3.ZERO and s > 0.1:
		var dir := h.normalized().lerp(wish_dir, t.double_jump_redirect)
		if dir.length() < 0.05:
			dir = wish_dir
		h = dir.normalized() * s
	return Vector3(h.x, maxf(t.double_jump_velocity, vel.y), h.z)

# --- wallrun -----------------------------------------------------------------

## Can a run start? Needs speed, and a wall that is roughly parallel to the heading (not head-on, not receding).
static func wallrun_heading_ok(vel: Vector3, wall_normal: Vector3, t: MovementTuning) -> bool:
	var h := horizontal(vel)
	var s := h.length()
	if s < t.wallrun_min_speed or absf(wall_normal.y) > 0.25:
		return false
	var d := h.normalized().dot(Vector3(wall_normal.x, 0.0, wall_normal.z).normalized())
	return d > -0.8 and d < 0.35

static func wallrun_gravity_scale(run_time: float, t: MovementTuning) -> float:
	var k := clampf(run_time / t.wallrun_max_time, 0.0, 1.0)
	return lerpf(t.wallrun_gravity_start, t.wallrun_gravity_end, k * k)

## One wallrun step: horizontal speed kept along the wall tangent, reduced curved gravity, small stick into the wall.
static func wallrun_step(vel: Vector3, wall_normal: Vector3, run_time: float, t: MovementTuning, dt: float) -> Vector3:
	var n := horizontal(wall_normal).normalized()
	var h := horizontal(vel)
	var tangent := h - n * h.dot(n)
	# Redirect once, excluding the stick push. Repeated wall ticks cannot build speed.
	if run_time == 0.0 and h.dot(n) < -t.wallrun_stick:
		var budget := sqrt(maxf(0.0, h.length_squared() - t.wallrun_stick * t.wallrun_stick))
		tangent = tangent.normalized() * lerpf(tangent.length(), budget, t.wallrun_redirect)
	var y := vel.y - t.gravity * wallrun_gravity_scale(run_time, t) * dt
	var v := tangent - n * t.wallrun_stick
	return Vector3(v.x, y, v.z)

## Wall jump: away from the wall + up, tangential (forward) speed kept. Caller refreshes the air jump.
static func walljump(vel: Vector3, wall_normal: Vector3, t: MovementTuning) -> Vector3:
	var n := horizontal(wall_normal).normalized()
	var h := horizontal(vel)
	var tangent := h - n * h.dot(n)
	var out := tangent + n * t.walljump_push
	return Vector3(out.x, t.walljump_up, out.z)

# --- mantle / vault ------------------------------------------------------------

static func classify_ledge(height: float, t: MovementTuning) -> int:
	if height < t.mantle_min_height or height > t.mantle_max_height:
		return Ledge.NONE
	return Ledge.VAULT if height <= t.vault_max_height else Ledge.MANTLE

## Position along a mantle path, p in 0..1: rise along the face first (60 %), then over the lip onto the ledge.
static func mantle_path(start: Vector3, end: Vector3, p: float) -> Vector3:
	var e := p * p * (3.0 - 2.0 * p)
	var rise := clampf(e / 0.6, 0.0, 1.0)
	var over := clampf((e - 0.45) / 0.55, 0.0, 1.0)
	var y := lerpf(start.y, end.y, rise * rise * (3.0 - 2.0 * rise))
	return Vector3(lerpf(start.x, end.x, over), y, lerpf(start.z, end.z, over))

# --- rope grapple --------------------------------------------------------------

## One rope step. `pos` is the player's centre, `length` the current rope length. Returns {vel, length, taut}.
## Distance constraint as a velocity projection: when taut the outward radial speed is removed (tangential kept, so
## gravity makes a real pendulum); the reel then adds inward speed up to reel_max_speed; the rope length follows the
## player inward (rate-limited, so fast inward swings leave it slack) and shortening keeps part of the angular momentum.
## 0 = zip toward the anchor, 1 = full swing: the anchor is well above and the player already moves.
static func swing_share(vel: Vector3, out: Vector3, t: MovementTuning) -> float:
	return smoothstep(0.35, 0.75, -out.y) * smoothstep(t.swing_speed_ref * 0.45, t.swing_speed_ref, hspeed(vel))

## Pushing with the swing adds speed along it, against the swing it does nothing (the air control brakes).
static func swing_pump(vel: Vector3, out: Vector3, wish_dir: Vector3, t: MovementTuning, dt: float) -> Vector3:
	var along := vel - out * vel.dot(out)
	if along.length() < 1.0 or wish_dir == Vector3.ZERO:
		return vel
	var way := along.normalized()
	var push := maxf(0.0, horizontal(way).dot(wish_dir)) * swing_share(vel, out, t)
	var room := 1.0 - smoothstep(t.grapple_soft_cap * 0.7, t.grapple_soft_cap, vel.length())
	return vel + way * t.swing_pump * push * room * dt

static func rope_step(vel: Vector3, pos: Vector3, anchor: Vector3, length: float, t: MovementTuning, dt: float, reel := true, low := false) -> Dictionary:
	var to := pos - anchor
	var d := to.length()
	if d < 0.05 or not is_finite(d):
		return {"vel": vel, "length": maxf(length, t.rope_min_length), "taut": false}
	var out := to / d
	var v := vel
	# Test tension against the cable the winch can take up this tick. Testing the
	# previous length incorrectly reported slack at normal reeling speeds.
	var new_len := length
	# Close to the ground the winch works at full speed, otherwise the arc would drag along the floor.
	var winch := 1.0 if low else lerpf(1.0, t.swing_reel_share, swing_share(vel, out, t))
	if reel:
		var slack := maxf(length - maxf(d, t.rope_min_length), 0.0)
		new_len -= minf(slack, t.reel_len_rate * dt)
	var taut := d >= new_len - 0.03
	if taut:
		var vr := v.dot(out)
		if vr > 0.0:
			v -= out * vr
	if reel and taut and d > t.rope_min_length + 0.1:
		var inward := -v.dot(out)
		if inward < t.reel_max_speed * winch:
			v -= out * minf(t.reel_accel * dt, t.reel_max_speed * winch - inward)
	if taut and new_len < length - 0.0001 and t.reel_ang_momentum > 0.0:
		var vr2 := v.dot(out)
		var tang := v - out * vr2
		# Fade only the extra winch energy near the swing cap. Keep incoming speed.
		var gain := 1.0 - smoothstep(t.soft_cap_speed, t.grapple_soft_cap, tang.length())
		var k := lerpf(1.0, minf(length / new_len, 1.2), t.reel_ang_momentum * gain)
		v = out * vr2 + tang * k
	return {"vel": v, "length": new_len, "taut": taut}

## Distance past the rope length (m) the body must be pulled back by after the move (0 when within length).
static func rope_overshoot(pos: Vector3, anchor: Vector3, length: float) -> float:
	return maxf(0.0, pos.distance_to(anchor) - length)

## Sag (m) of a loose rope between two points: parabola approximation of the extra length.
static func rope_sag(dist: float, length: float) -> float:
	var extra := length - dist
	if extra <= 0.0 or dist < 0.01:
		return 0.0
	return sqrt(3.0 * dist * extra / 8.0)
