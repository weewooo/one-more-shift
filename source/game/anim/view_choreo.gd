class_name ViewChoreo
extends RefCounted
## Pure timing curves of the first-person choreography (reload, draw, kick, inspect, bob). Returned poses are offsets:
## [position (m, view space), rotation (deg: pitch, yaw, roll)]. RevolverView adds them on top of its spring layers.

static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / maxf(b - a, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Plan = [open, insert_1 .. insert_n, close] in seconds from the reload start (WeaponHolder.reload_plan).
static func plan_open(plan: Array) -> float:
	return float(plan[0]) if plan.size() > 0 else 0.0

static func plan_close(plan: Array) -> float:
	return float(plan[plan.size() - 1]) if plan.size() > 1 else 1.8

static func plan_first_insert(plan: Array) -> float:
	return float(plan[1]) if plan.size() > 2 else plan_close(plan)

## Revolver: roll the frame left to swing the cylinder out, muzzle up to dump the empties, muzzle down to feed rounds,
## then roll back as the cylinder is flicked closed.
static func revolver_reload(t: float, plan: Array, m: ViewMotion) -> Array:
	var open := plan_open(plan)
	var close := plan_close(plan)
	var first := plan_first_insert(plan)
	var into := smooth(open, open + 0.2, t)
	var out := smooth(close - 0.04, close + 0.26, t)
	var w := into * (1.0 - out)
	var eject := smooth(open + 0.12, open + 0.3, t) * (1.0 - smooth(first - 0.22, first - 0.04, t))
	var feed := smooth(first - 0.22, first - 0.04, t) * (1.0 - smooth(close - 0.12, close, t))
	var pitch := m.reload_pitch * w + m.eject_pitch * eject - 18.0 * feed
	var pos := m.reload_pos * w + Vector3(0.0, 0.05 * eject, 0.03 * eject) + Vector3(0.01, -0.015, -0.01) * feed
	return [pos, Vector3(pitch, 8.0 * w, m.reload_roll * w)]

## Pump: roll the gun so the loading port faces the support hand, a push per shell, the rack at close.
static func pump_reload(t: float, plan: Array, m: ViewMotion) -> Array:
	var open := plan_open(plan)
	var close := plan_close(plan)
	var into := smooth(open, open + 0.22, t)
	var out := smooth(close - 0.1, close + 0.2, t)
	var w := into * (1.0 - out)
	return [m.reload_pos * w, Vector3(m.reload_pitch * w, -6.0 * w, m.reload_roll * w)]

## Mag-fed gun (smg, ar), plan = [mag_out, mag_in, charge]: the gun tilts toward the support hand and the muzzle lifts while
## the magazine is swapped, then rocks back as the charging handle is racked.
static func mag_reload(t: float, plan: Array, m: ViewMotion) -> Array:
	if plan.size() < 3:
		return [Vector3.ZERO, Vector3.ZERO]
	var a := float(plan[0])
	var c := float(plan[2])
	var w := smooth(a - 0.25, a + 0.05, t) * (1.0 - smooth(c + 0.12, c + 0.42, t))
	var rack := smooth(c - 0.14, c - 0.02, t) * (1.0 - smooth(c - 0.02, c + 0.12, t))
	var pos := m.reload_pos * w + Vector3(0.0, 0.0, 0.012) * rack
	return [pos, Vector3(m.reload_pitch * w - 3.0 * rack, 6.0 * w, m.reload_roll * w)]

## Support hand of a mag reload at `t`: [well, pouch, insert, handle, pull] weights, all 0..1.
## well = hand at the magazine well, pouch = down fetching the fresh magazine (between mag_out and mag_in),
## insert = pulse centred on mag_in, handle = hand on the charging handle, pull = handle racked back (peaks just before charge).
static func mag_hand(t: float, plan: Array) -> Array:
	if t < 0.0 or plan.size() < 3:
		return [0.0, 0.0, 0.0, 0.0, 0.0]
	var a := float(plan[0])
	var b := float(plan[1])
	var c := float(plan[2])
	var handle := smooth(c - 0.35, c - 0.12, t) * (1.0 - smooth(c + 0.28, c + 0.5, t))
	var well := smooth(a - 0.3, a - 0.08, t) * (1.0 - smooth(c - 0.35, c - 0.15, t))
	var pouch := smooth(a + 0.05, a + 0.22, t) * (1.0 - smooth(b - 0.35, b - 0.15, t))
	var d := (t - b) / 0.07
	var pull := smooth(c - 0.14, c - 0.02, t) * (1.0 - smooth(c - 0.02, c + 0.1, t))
	return [well, pouch, exp(-d * d), handle, pull]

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

## Support-hand weights of a reload at `t` s (plan = open, inserts..., close): reach (hand at the weapon side),
## insert (0..1 pulse centred on each insert moment), fetch (hand down at the pouch between rounds).
static func reload_hand(t: float, plan: Array) -> Vector3:
	if t < 0.0 or plan.size() < 2:
		return Vector3.ZERO
	var open := float(plan[0])
	var close := float(plan[plan.size() - 1])
	var reach := smooth(open, open + 0.18, t) * (1.0 - smooth(close + 0.02, close + 0.3, t))
	var insert := 0.0
	for i in range(1, plan.size() - 1):
		var d := (t - float(plan[i])) / 0.075
		insert = maxf(insert, exp(-d * d))
	var first := float(plan[1]) if plan.size() > 2 else close
	var feeding := smooth(first - 0.3, first - 0.12, t) * (1.0 - smooth(close - 0.15, close, t))
	return Vector3(reach, insert, feeding * (1.0 - insert))

