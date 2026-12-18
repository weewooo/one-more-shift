extends RefCounted
## Headless unit tests of the procedural animation math: Spring3, TwoBoneIK, ViewChoreo curves, reload hand plan,
## enemy flail pattern.


func run() -> Array:
	var f: Array = []
	# --- spring: an impulse overshoots (damping < 1), then settles back to the target at any frame rate
	for dt in [1.0 / 30.0, 1.0 / 144.0, 0.1]:
		var s := Spring3.new(4.0, 0.5)
		s.impulse(Vector3(10, 0, 0))
		var peak := 0.0
		var undershoot := 0.0
		var t := 0.0
		while t < 3.0:
			s.step(dt)
			peak = maxf(peak, s.value.x)
			undershoot = minf(undershoot, s.value.x)
			t += dt
		if peak <= 0.05 or undershoot >= 0.0:
			f.append("spring must rise and overshoot (dt %.3f: peak %.3f, under %.3f)" % [dt, peak, undershoot])
		if not s.settled(0.002):
			f.append("spring did not settle in 3 s at dt %.3f (%s)" % [dt, s.value])
	# --- two-bone IK: both bone lengths hold, the elbow bends toward the pole, unreachable goals straighten
	var root := Vector3(0.25, -0.5, 0.1)
	var goal := Vector3(0.05, -0.15, -0.45)
	var e := TwoBoneIK.elbow(root, goal, 0.34, 0.35, Vector3(0.7, -1.3, -0.2))
	if absf(e.distance_to(root) - 0.34) > 0.001 or absf(e.distance_to(goal) - 0.35) > 0.001:
		f.append("IK bone lengths not kept: %.3f / %.3f" % [e.distance_to(root), e.distance_to(goal)])
	var mid := (root + goal) * 0.5
	if (e - mid).dot(Vector3(0.7, -1.3, -0.2) - mid) <= 0.0:
		f.append("IK elbow must bend toward the pole")
	var far := TwoBoneIK.elbow(Vector3.ZERO, Vector3(0, 0, -5), 0.3, 0.3, Vector3(0, -1, 0))
	if far.distance_to(Vector3(0, 0, -0.3)) > 0.01:
		f.append("IK out of reach must straighten toward the goal (%s)" % far)
	# --- reload choreography: neutral before / after, rolled while loading, muzzle up while ejecting (revolver)
	var m := load("res://game/anim/profiles/revolver.tres") as ViewMotion
	var plan: Array[float] = [0.0, 0.45, 0.72, 0.99, 1.26, 1.53, 1.85]
	var before: Array = ViewChoreo.revolver_reload(-0.1, plan, m)
	var after: Array = ViewChoreo.revolver_reload(2.4, plan, m)
	if (before[1] as Vector3).length() > 0.01 or (after[1] as Vector3).length() > 0.01:
		f.append("reload pose must be neutral outside the reload")
	var during: Vector3 = ViewChoreo.revolver_reload(0.9, plan, m)[1]
	if during.z > m.reload_roll * 0.8:
		f.append("revolver must be rolled while loading (roll %.1f)" % during.z)
	var eject: Vector3 = ViewChoreo.revolver_reload(0.3, plan, m)[1]
	if eject.x < m.eject_pitch * 0.6:
		f.append("revolver muzzle must point up to dump the empties (pitch %.1f)" % eject.x)
	var evs := ViewChoreo.events_between(plan, 0.4, 1.0)
	if evs.size() != 3 or evs[0][0] != "insert":
		f.append("expected three insert events between 0.4 and 1.0 s, got %s" % [evs])
	if ViewChoreo.events_between(plan, 1.8, 1.9) != [["close", 6]]:
		f.append("close event missing")
	# support hand: at the weapon during inserts, at the pouch between them, home before / after
	var at_insert := ViewChoreo.reload_hand(0.72, plan)
	var between := ViewChoreo.reload_hand(0.855, plan)
	if at_insert.y < 0.9 or between.y > 0.3 or between.z < 0.5:
		f.append("support hand insert/fetch rhythm wrong: %s / %s" % [at_insert, between])
	if ViewChoreo.reload_hand(-1.0, plan) != Vector3.ZERO or ViewChoreo.reload_hand(2.4, plan).x > 0.01:
		f.append("support hand must be home outside the reload")
	# draw: lowered at 1, neutral at 0; kick: chambers before the strike, overshoots, returns
	if (ViewChoreo.draw_pose(0.0, m)[0] as Vector3).length() > 0.001 or (ViewChoreo.draw_pose(1.0, m)[0] as Vector3).y > -0.1:
		f.append("draw pose ends wrong")
	var k1 := ViewChoreo.kick_leg(0.05).x
	var k2 := ViewChoreo.kick_leg(0.13).x
	if not (k1 > 0.05 and k1 < 0.3 and k2 > 1.0 and ViewChoreo.kick_leg(0.5) == Vector2.ZERO):
		f.append("kick curve: chamber %.2f strike %.2f" % [k1, k2])
	# --- enemy flail: arms alternate (left/right in opposition), legs pedal against the arms, unknown bones stay still
	var l := EnemyPhysical.flail_spin("LeftArm", 0.0, 1.0)
	var r := EnemyPhysical.flail_spin("RightArm", 0.0, 1.0)
	if l.x * r.x >= 0.0:
		f.append("arms must windmill in alternation (%s / %s)" % [l, r])
	if EnemyPhysical.flail_spin("LeftUpLeg", 0.0, 1.0).x * l.x >= 0.0:
		f.append("legs must pedal against the arms")
	if EnemyPhysical.flail_spin("Hips", 1.0, 1.0) != Vector3.ZERO:
		f.append("hips are not driven")
	return f
