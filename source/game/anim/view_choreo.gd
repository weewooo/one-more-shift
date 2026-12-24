class_name ViewChoreo
extends RefCounted
## Pure timing curves of the first-person choreography (draw, kick, inspect, bob; reloads are in weapons/reload_moves.gd). Returned poses are offsets:
## [position (m, view space), rotation (deg: pitch, yaw, roll)]. RevolverView adds them on top of its spring layers.

static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / maxf(b - a, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Insert / close moments crossed between t0 (exclusive) and t1 (inclusive): ["insert"|"close", index].
static func events_between(plan: Array, t0: float, t1: float) -> Array:
	var out: Array = []
	for i in range(1, plan.size()):
		var tk := float(plan[i])
		if tk > t0 and tk <= t1:
			out.append(["close" if i == plan.size() - 1 else "insert", i])
	return out

## Draw: 1 = holstered (below the frame), 0 = ready. Ease-out with a small overshoot past ready.
static func draw_pose(d: float, m: ViewMotion) -> Array:
	var k := clampf(d, 0.0, 1.0)
	var e := k * k * k   # ease-out in time: the weapon is in frame early and settles slowly
	var over := sin(clampf(1.0 - k, 0.0, 1.0) * PI) * 0.12 * (1.0 - k)
	return [m.draw_pos * e - Vector3(0, over * 0.02, 0), m.draw_rot * e + Vector3(over * 18.0, 0, 0)]

## Kick (t seconds since the kick): chamber 0..0.07, strike 0.07..0.13 with overshoot, hold, recover by 0.36.
## Returns leg extension 0..1.15 (overshoot) and the body counter-motion weight 0..1.
const KICK_CONTACT := 0.12

static func kick_leg(t: float) -> Vector2:
	if t < 0.0 or t > 0.4:
		return Vector2.ZERO
	var chamber := smooth(0.0, 0.07, t) * 0.25
	var strike := smooth(0.06, KICK_CONTACT, t) * 0.9
	var over := sin(PI * clampf((t - 0.1) / 0.08, 0.0, 1.0)) * 0.15
	var back := smooth(0.18, 0.36, t)
	var ext := (chamber + strike + over) * (1.0 - back)
	var body := smooth(0.0, 0.08, t) * (1.0 - smooth(0.16, 0.38, t))
	return Vector2(ext, body)

## Inspect (p = 0..1 of inspect_time): turn the weapon to show the left side, then the top, then back.
static func inspect_pose(p: float) -> Array:
	if p <= 0.0 or p >= 1.0:
		return [Vector3.ZERO, Vector3.ZERO]
	var a := smooth(0.0, 0.18, p) * (1.0 - smooth(0.42, 0.55, p))
	var b := smooth(0.45, 0.6, p) * (1.0 - smooth(0.8, 0.97, p))
	var pos := Vector3(-0.07, 0.03, 0.05) * a + Vector3(-0.05, 0.05, 0.03) * b
	var rot := Vector3(8.0, 28.0, -62.0) * a + Vector3(38.0, 12.0, 20.0) * b
	return [pos, rot]

## Walk bob: figure eight (x once, y twice per stride) plus roll. `phase` in radians of the stride cycle.
static func bob(phase: float, amt: float, m: ViewMotion) -> Array:
	var pos := Vector3(sin(phase) * m.bob_amp.x, -absf(cos(phase)) * m.bob_amp.y, -sin(phase * 2.0) * m.bob_amp.z * 0.5) * amt
	return [pos, Vector3(absf(sin(phase)) * 1.2, sin(phase) * 0.8, sin(phase) * m.bob_roll) * amt]
