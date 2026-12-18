extends RefCounted
## Headless logic for M2a: slide, double jump, wallrun, walljump, mantle classification, soft speed cap (pure math, MovementMath).
## Real-physics checks (states, geometry) are in tests/smoke_movement.tscn.

const DT := 1.0 / 120.0

func run() -> Array:
	var f: Array = []
	var t: MovementTuning = load("res://game/data/default_movement.tres")
	_slide(f, t)
	_double_jump(f, t)
	_wallrun(f, t)
	_mantle(f, t)
	_chain(f, t)
	return f

func _hs(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()

func _slide(f: Array, t: MovementTuning) -> void:
	# boost: raises speed once, never above the boost cap, never lowers speed
	var v := Vector3(0, 0, -t.sprint_speed)
	var b := MovementMath.apply_slide_boost(v, t)
	if _hs(b) <= t.sprint_speed + 0.5 or _hs(b) > t.slide_boost_max_speed + 0.01:
		f.append("slide boost %.2f out of range" % _hs(b))
	var fast := MovementMath.apply_slide_boost(Vector3(0, 0, -13.0), t)
	if _hs(fast) < 12.99:
		f.append("slide boost must never lower speed")
	# decay on flat ground: monotonic, friction rising, ends below slide_end_speed within slide_max_time
	var s := b
	var time := 0.0
	var prev := _hs(s)
	var mono := true
	while _hs(s) > t.slide_end_speed and time < t.slide_max_time:
		s = MovementMath.slide_step(s, Vector3.UP, Vector3.ZERO, time, t, DT)
		time += DT
		if _hs(s) > prev + 0.0001:
			mono = false
		prev = _hs(s)
	if not mono:
		f.append("flat slide speed must decay monotonically")
	if time < 0.8 or time > 2.2:
		f.append("flat slide lasts %.2f s, expected ~0.8-2.2" % time)
	if MovementMath.slide_friction(0.0, t) >= MovementMath.slide_friction(1.0, t):
		f.append("slide friction must rise over time")
	if MovementMath.slide_friction(0.0, t) > t.friction * 0.2:
		f.append("slide friction at start must be far below walking friction")
	# slope: 14 degree downhill (normal tilts toward +z, downhill is +z) accelerates; uphill slows faster than flat
	var n := Vector3(0, cos(deg_to_rad(14)), sin(deg_to_rad(14)))
	var down := MovementMath.slide_step(Vector3(0, 0, 8), n, Vector3.ZERO, 0.5, t, 0.1)
	var flat := MovementMath.slide_step(Vector3(0, 0, 8), Vector3.UP, Vector3.ZERO, 0.5, t, 0.1)
	var up := MovementMath.slide_step(Vector3(0, 0, -8), n, Vector3.ZERO, 0.5, t, 0.1)
	var flat_up := MovementMath.slide_step(Vector3(0, 0, -8), Vector3.UP, Vector3.ZERO, 0.5, t, 0.1)
	if _hs(down) <= _hs(flat) + 0.1:
		f.append("downhill slide must be faster than flat (%.2f vs %.2f)" % [_hs(down), _hs(flat)])
	if _hs(up) >= _hs(flat_up) - 0.1:
		f.append("uphill slide must be slower than flat")
	# steering turns the heading but keeps it a slide (speed only loses friction)
	var st := MovementMath.slide_step(Vector3(0, 0, -9), Vector3.UP, Vector3.RIGHT, 0.0, t, 0.1)
	if st.x <= 0.01:
		f.append("slide must steer toward the wish direction")
	# slide-hop: jump out of the slide keeps all horizontal momentum (no friction on the jump tick)
	var sl := MovementMath.slide_step(b, Vector3.UP, Vector3.ZERO, 0.3, t, DT)
	var hop := Locomotion.step_velocity(sl, true, Vector3.ZERO, 0.0, true, t, DT)
	if hop.y < t.jump_velocity - 0.01 or _hs(hop) < _hs(sl) - 0.01:
		f.append("slide-hop must keep horizontal momentum (%.2f -> %.2f) and jump" % [_hs(sl), _hs(hop)])

func _double_jump(f: Array, t: MovementTuning) -> void:
	if t.air_jumps != 1:
		f.append("default air_jumps should be 1 (one extra jump)")
	var v := Vector3(0, -3.0, -8.0)
	var d := MovementMath.double_jump(v, Vector3.ZERO, t)
	if d.y < t.double_jump_velocity - 0.001 or absf(_hs(d) - 8.0) > 0.01 or d.z > -7.9:
		f.append("double jump: lift + keep momentum failed: %s" % str(d))
	# rising faster than the jump gives: never reduce upward speed
	if MovementMath.double_jump(Vector3(0, 12.0, -5.0), Vector3.ZERO, t).y < 12.0:
		f.append("double jump must not lower upward speed")
	# redirect toward the wish direction, speed preserved
	var r := MovementMath.double_jump(v, Vector3.RIGHT, t)
	if r.x <= 1.0 or absf(_hs(r) - 8.0) > 0.01:
		f.append("double jump redirect wrong: %s" % str(r))
	# opposite wish: still preserves speed (no zeroing)
	var o := MovementMath.double_jump(v, Vector3(0, 0, 1), t)
	if _hs(o) < 7.9:
		f.append("double jump against the heading must keep speed")

func _wallrun(f: Array, t: MovementTuning) -> void:
	var wall_n := Vector3(1, 0, 0)    # wall faces +x, we run along z on its +x side
	# start conditions: speed, heading parallel, wall vertical
	if not MovementMath.wallrun_heading_ok(Vector3(0, 0, -7), wall_n, t):
		f.append("wallrun must start along a wall at speed")
	if MovementMath.wallrun_heading_ok(Vector3(0, 0, -2), wall_n, t):
		f.append("wallrun must not start below min speed")
	if MovementMath.wallrun_heading_ok(Vector3(-7, 0, 0), wall_n, t):
		f.append("wallrun must not start running head-on into the wall")
	if MovementMath.wallrun_heading_ok(Vector3(7, 0, 0), wall_n, t):
		f.append("wallrun must not start moving away from the wall")
	if MovementMath.wallrun_heading_ok(Vector3(0, 0, -7), Vector3(0, 1, 0), t):
		f.append("floors/ceilings are not wallrun surfaces")
	# gravity curve: starts low, rises, bounded; total fall over the full run is small
	var g0 := MovementMath.wallrun_gravity_scale(0.0, t)
	var g1 := MovementMath.wallrun_gravity_scale(t.wallrun_max_time, t)
	if g0 >= g1 or g1 > 0.6 or g0 < 0.0:
		f.append("wallrun gravity curve wrong (%.2f -> %.2f)" % [g0, g1])
	var v := Vector3(0, 0, -7)
	var y := 0.0
	var time := 0.0
	while time < t.wallrun_max_time:
		v = MovementMath.wallrun_step(v, wall_n, time, t, DT)
		y += v.y * DT
		time += DT
	if y < -3.0:
		f.append("wallrun sinks %.2f m over its duration (too much)" % y)
	if absf(v.z + 7.0) > 0.05:
		f.append("wallrun must keep tangential speed (%.2f)" % v.z)
	if v.x >= 0.0:
		f.append("wallrun must stick toward the wall")
	if absf(t.wallrun_max_time - 1.75) > 0.3:
		f.append("wallrun duration should be ~1.75 s")
	# walljump: away from wall + up, forward speed kept
	var w := MovementMath.walljump(Vector3(-1.0, -2.0, -7.0), wall_n, t)
	if w.x < t.walljump_push - 0.01 or absf(w.y - t.walljump_up) > 0.01 or absf(w.z + 7.0) > 0.01:
		f.append("walljump vector wrong: %s" % str(w))

func _mantle(f: Array, t: MovementTuning) -> void:
	var cases := {0.2: MovementMath.Ledge.NONE, 0.45: MovementMath.Ledge.NONE, 0.6: MovementMath.Ledge.VAULT,
			1.0: MovementMath.Ledge.VAULT, 1.2: MovementMath.Ledge.MANTLE, 1.9: MovementMath.Ledge.MANTLE, 2.0: MovementMath.Ledge.NONE}
	for h in cases:
		if MovementMath.classify_ledge(h, t) != cases[h]:
			f.append("ledge %.2f m classified %d, expected %d" % [h, MovementMath.classify_ledge(h, t), cases[h]])
	# path: monotonic height, starts/ends exactly, rises along the face before moving over the lip
	var a := Vector3(0, 0, 0)
	var b := Vector3(0, 1.5, -1.0)
	if MovementMath.mantle_path(a, b, 0.0).distance_to(a) > 0.001 or MovementMath.mantle_path(a, b, 1.0).distance_to(b) > 0.001:
		f.append("mantle path endpoints wrong")
	var last := -1.0
	var step_max := 0.0
	var prev := a
	for i in 31:
		var p := MovementMath.mantle_path(a, b, i / 30.0)
		if p.y < last - 0.0001:
			f.append("mantle path height must be monotonic")
			break
		last = p.y
		step_max = maxf(step_max, p.distance_to(prev))
		prev = p
	if step_max > 0.25:
		f.append("mantle path has a snap (%.2f m in 1/30 of the time)" % step_max)
	if MovementMath.mantle_path(a, b, 0.25).z < -0.01:
		f.append("mantle must rise along the face before moving over the lip")
	if t.mantle_time < 0.25 or t.mantle_time > 0.35 or t.vault_time >= t.mantle_time:
		f.append("mantle/vault times out of the intended range")

func _chain(f: Array, t: MovementTuning) -> void:
	# soft cap: no effect below, graded drag above, never a hard clamp
	var below := MovementMath.soft_cap(Vector3(0, 0, -t.soft_cap_speed - 0.0), t, DT)
	if absf(_hs(below) - t.soft_cap_speed) > 0.001:
		f.append("soft cap must not touch speed at the cap")
	var over := MovementMath.soft_cap(Vector3(0, 5.0, -20.0), t, DT)
	if _hs(over) >= 20.0 or _hs(over) < 19.0 or over.y != 5.0:
		f.append("soft cap should drag gradually above the cap, vertical untouched (%.3f)" % _hs(over))
	# worst case chain: slide boost + slide-hops + double jump + walljump repeatedly, speed must settle below ~1.2x cap
	var v := Vector3(0, 0, -t.sprint_speed)
	var peak := 0.0
	for cycle in 12:
		v = MovementMath.apply_slide_boost(v, t)             # (cooldown-free worst case)
		for i in 30:
			v = MovementMath.slide_step(v, Vector3.UP, Vector3.ZERO, i * DT, t, DT)
			v = MovementMath.soft_cap(v, t, DT)
		v = Locomotion.step_velocity(v, true, Vector3.ZERO, 0.0, true, t, DT)
		v = MovementMath.double_jump(v, Vector3(0, 0, -1), t)
		var w := MovementMath.walljump(v, Vector3(1, 0, 0), t)
		v = Vector3(w.x * 0.0, v.y, w.z - 2.5)                # worst case: wall kick adds forward speed too
		for i in 90:
			v = Locomotion.step_velocity(v, false, Vector3.ZERO, 0.0, false, t, DT)
			v = MovementMath.soft_cap(v, t, DT)
			peak = maxf(peak, _hs(v))
	if peak > t.soft_cap_speed * 1.25:
		f.append("chain speed %.2f exceeds 1.25x soft cap" % peak)
