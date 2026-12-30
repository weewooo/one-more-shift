class_name LashMotion
extends RefCounted
## Pure presentation math for the lash: travelling crack wave, strand taper, cast/recoil timing. No state, no nodes.

const CAST_TIME := 0.07        ## hook flies from the hand to the target
const WIND_UP := 0.035         ## slack pull-back before the cast
const WAVE_CYCLES := 1.65
const WAVE_SPEED := 9.0        ## cycles/s the ripple travels hand -> tip
const WAVE_DECAY := 6.0
const CRACK_TIME := 0.09       ## window after arrival where the tip whips hardest
const TAPER_HAND := 1.35
const TAPER_TIP := 0.55

## Strand radius multiplier at rope fraction f (0 = hand, 1 = hook).
static func taper(f: float) -> float:
	return lerpf(TAPER_HAND, TAPER_TIP, smoothstep(0.0, 1.0, clampf(f, 0.0, 1.0)))

const HOOK_SPEED := 120.0     ## m/s the visible hook travels (CAST_TIME is the floor, CAST_TIME_MAX the cap)
const CAST_TIME_MAX := 0.16
const DIP := 0.05              ## m the hook sinks back into the muzzle during the wind-up (fixed, not a share of the span)
const TRAIL_SLACK := 0.07      ## rope slack share of the span while the hook is still flying (trails, then snaps taut)

## Visible hook flight time for a target `dist` m away: fast but readable, longer for far targets.
static func cast_time(dist: float) -> float:
	return clampf(dist / HOOK_SPEED, CAST_TIME, CAST_TIME_MAX)

## Cast progress 0..1 with a short anticipation dip (slightly negative before launching).
static func cast_progress(age: float, cast := CAST_TIME) -> float:
	if age < WIND_UP:
		return -0.06 * sin(PI * age / WIND_UP)
	var u := clampf((age - WIND_UP) / cast, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)

static func arrived(age: float, cast := CAST_TIME) -> bool:
	return age >= WIND_UP + cast

## Hook tip while casting from `hand` toward `end`: the dip is at most DIP metres back toward the hand side (it used to be
## 6 % of the span, which put the tip behind the camera for far targets and drew the rope as huge black sticks).
static func cast_tip(hand: Vector3, end: Vector3, progress: float) -> Vector3:
	var span := end - hand
	var d := span.length()
	if d < 0.001:
		return hand
	if progress < 0.0:
		return hand + span / d * maxf(progress / 0.06, -1.0) * DIP
	return hand + span * progress

## Hook head scale by distance from the eye: the claw is world sized (~0.2 m), so at the muzzle (0.5 m from the eye) it
## would cover the launcher. It grows out of the barrel over the first metres of flight.
static func hook_scale(eye_dist: float) -> float:
	return clampf((eye_dist - 0.35) / 1.6, 0.06, 1.0)

## Wave envelope: amplitude (m) decaying after arrival, 0 before.
static func wave_amp(since_arrival: float, dist: float, strength := 1.0) -> float:
	if since_arrival < 0.0:
		return 0.0
	var kick := 1.0 + 1.5 * clampf(1.0 - since_arrival / CRACK_TIME, 0.0, 1.0)
	return minf(0.35, 0.009 * strength * minf(dist, 20.0) ** 0.7 * kick) * exp(-since_arrival * WAVE_DECAY)

## Amplitude (m) of a taut rope with somebody on it: a hum with the speed, a hard tremble before he is free. Independent of the
## motion option on purpose, it is the warning.
static func tremble(speed: float, strain: float) -> float:
	return 0.003 * clampf((speed - 12.0) / 12.0, 0.0, 1.0) + (0.0 if strain <= 0.0 else lerpf(0.004, 0.018, strain) + (0.012 if strain > 0.83 else 0.0))

## Offset vector at fraction f. side/up span the plane perpendicular to the rope. Zero at both pinned ends.
static func wave_offset(f: float, since_arrival: float, amp: float, side: Vector3, up: Vector3) -> Vector3:
	if amp <= 0.0:
		return Vector3.ZERO
	var phase := TAU * (f * WAVE_CYCLES - since_arrival * WAVE_SPEED)
	var pin := sin(PI * clampf(f, 0.0, 1.0))
	return (side * sin(phase) + up * cos(phase) * 0.45) * amp * pin * (0.4 + 0.6 * f)

## Fills `out` (same size as pts) with pts + wave offsets. Allocation-free when sizes match.
static func apply_wave(pts: PackedVector3Array, out: PackedVector3Array, since_arrival: float, amp: float) -> void:
	if out.size() != pts.size():
		out.resize(pts.size())
	var n := pts.size()
	if n < 2:
		return
	var d := pts[n - 1] - pts[0]
	var side := Vector3.RIGHT
	var up := Vector3.UP
	if d.length() > 0.001:
		d = d.normalized()
		var ref := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
		side = d.cross(ref).normalized()
		up = side.cross(d).normalized()
	for i in n:
		out[i] = pts[i] + wave_offset(float(i) / float(n - 1), since_arrival, amp, side, up)

## Particle budget scaled by the FX preset (0 = skip). Low preset keeps a token puff, reduced motion keeps none of the shake.
static func puff_amount(base: int, particle_scale: float) -> int:
	return 0 if particle_scale <= 0.0 else maxi(3, int(round(base * clampf(particle_scale, 0.0, 1.5))))
