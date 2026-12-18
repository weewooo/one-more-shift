extends RefCounted
## Headless logic for the rope grapple (pure MovementMath rope maths, soft cap override, sound fallback).
## Real-physics checks (attach/miss/range/obstruction/spam) are in tests/smoke_grapple.tscn.

const DT := 1.0 / 120.0

func run() -> Array:
	var f: Array = []
	var t: MovementTuning = load("res://game/data/default_movement.tres")
	var anchor := Vector3(0, 10, 0)
	# taut rope removes only the outward radial speed, tangential speed is kept
	var r := MovementMath.rope_step(Vector3(5, 3, 0), Vector3(10, 0, 0), Vector3.ZERO, 10.0, t, DT, false)
	if absf(r["vel"].x) > 0.01:
		f.append("outward radial speed not removed or tangent damaged: %s" % str(r["vel"]))
	if absf(r["vel"].y - 3.0) > 0.01:
		f.append("tangential speed lost: %s" % str(r["vel"]))
	# slack rope: untouched
	var s := MovementMath.rope_step(Vector3(5, 3, 0), Vector3(0, 8, 0), anchor, 10.0, t, DT, true)
	if s["taut"] or (s["vel"] - Vector3(5, 3, 0)).length() > 0.0001:
		f.append("slack rope must not touch velocity: %s" % str(s))
	# pendulum without reel: swings in, passes beneath, reverses; length never exceeded
	var tn: MovementTuning = t.duplicate()
	tn.reel_len_rate = 0.0
	var pos := Vector3(6, 2, 0)
	var vel := Vector3.ZERO
	var len := pos.distance_to(anchor)
	var min_vx := 0.0
	var max_vx := 0.0
	var max_over := 0.0
	var ok := true
	for i in 120 * 6:
		vel.y -= tn.gravity * DT
		var st := MovementMath.rope_step(vel, pos, anchor, len, tn, DT, false)
		vel = st["vel"]
		len = st["length"]
		pos += vel * DT
		var over := MovementMath.rope_overshoot(pos, anchor, len)
		max_over = maxf(max_over, over)
		if over > 0.0:
			pos += (anchor - pos).normalized() * over
		min_vx = minf(min_vx, vel.x)
		max_vx = maxf(max_vx, vel.x)
		if not (is_finite(pos.x) and is_finite(vel.x) and is_finite(vel.y)):
			ok = false
			break
	if not ok:
		f.append("pendulum produced NaN")
	if min_vx > -4.0 or max_vx < 2.0:
		f.append("pendulum did not swing through and reverse (vx %.2f .. %.2f)" % [min_vx, max_vx])
	if max_over > 0.2:
		f.append("rope stretched %.3f m per step" % max_over)
	# reel: shortens the rope to the minimum, never below, speeds stay finite and bounded
	pos = Vector3(6, 2, 0)
	vel = Vector3.ZERO
	len = pos.distance_to(anchor)
	var max_speed := 0.0
	for i in 120 * 8:
		vel.y -= t.gravity * DT
		var st2 := MovementMath.rope_step(vel, pos, anchor, len, t, DT, true)
		vel = st2["vel"]
		len = st2["length"]
		pos += vel * DT
		var o2 := MovementMath.rope_overshoot(pos, anchor, len)
		if o2 > 0.0:
			pos += (anchor - pos).normalized() * o2
		max_speed = maxf(max_speed, vel.length())
		if not is_finite(vel.length()) or not is_finite(pos.length()):
			f.append("reel produced NaN")
			break
	if len < t.rope_min_length - 0.001 or len > 10.1:
		f.append("reel length %.2f out of range" % len)
	if max_speed > 40.0:
		f.append("reel speed ran away: %.1f" % max_speed)
	# soft cap: the grapple cap lets a roped player exceed the normal cap; above it drag still applies
	var v := Vector3(0, 0, -20.0)
	if MovementMath.soft_cap(v, t, DT, t.grapple_soft_cap).length() < 19.999:
		f.append("grapple cap should not drag 20 m/s")
	if MovementMath.soft_cap(v, t, DT).length() >= 19.999:
		f.append("normal soft cap should drag 20 m/s")
	if MovementMath.soft_cap(Vector3(0, 0, -30.0), t, DT, t.grapple_soft_cap).length() >= 29.999:
		f.append("drag must still apply above the grapple cap")
	if MovementMath.rope_sag(10.0, 10.0) != 0.0 or MovementMath.rope_sag(10.0, 11.0) <= 0.0:
		f.append("rope sag only when slack")
	# sounds: absent names are skipped quietly
	if Sfx.exists(&"definitely_missing_sound"):
		f.append("missing sound reported as existing")
	Sfx.play(&"definitely_missing_sound")
	return f
