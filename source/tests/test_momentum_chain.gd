extends RefCounted

func run() -> Array:
	var failures: Array = []
	var t := MovementTuning.new()
	var lift := Locomotion.rope_jump_speed(-12.0, t)
	if not is_equal_approx(lift, t.grapple_jump_boost):
		failures.append("Loaded grapple should catch a fall")
	for i in 100:
		lift = Locomotion.rope_jump_speed(lift, t)
	if lift > t.reel_max_speed + t.grapple_jump_boost or Locomotion.rope_jump_speed(32.0, t) != 32.0:
		failures.append("Rope dismount must cap added lift without stealing momentum")
	var loco := Locomotion.new()
	loco.tuning = t
	loco._start_wallrun({"normal": Vector3.RIGHT, "side": -1.0}, 42)
	loco._on_grapple_attached()
	if not loco._wall_locked(42, Vector3.RIGHT) or loco._wall_coyote > 0.0:
		failures.append("Grapple must lock the old wall and retire the wall jump")
	loco.import_state(loco.export_state())
	if not loco._wall_locked(91, Vector3.RIGHT) or loco._wall_locked(17, Vector3.LEFT):
		failures.append("Reconciliation must keep wall lock while permitting a transfer")
	loco.free()
	for hz: int in [60, 120, 240]:
		var dt := 1.0 / hz
		var sprint := Vector3.FORWARD * 15.0
		var braking := sprint
		var slide := MovementMath.apply_slide_boost(Vector3.FORWARD * t.sprint_speed, t)
		for i in int(hz / 4):
			sprint = Locomotion.step_velocity(sprint, true, Vector3.FORWARD, t.sprint_speed, false, t, dt)
			braking = Locomotion.step_velocity(braking, true, Vector3.ZERO, 0.0, false, t, dt)
			slide = MovementMath.slide_step(slide, Vector3.UP, Vector3.FORWARD, (i + 1) * dt, t, dt)
		if not (13.30 < -sprint.z and -sprint.z < 13.40 and braking.length() < 2.0):
			failures.append("Sprint retention or neutral braking at %d Hz" % hz)
		if not (12.70 < -slide.z and -slide.z < 12.75):
			failures.append("Slide must keep a usable hop window at %d Hz" % hz)
		var incoming := Vector3(-9.0, 0.0, -12.0)
		var wall := MovementMath.wallrun_step(incoming, Vector3.RIGHT, 0.0, t, dt)
		if -wall.z < 13.9 or MovementMath.hspeed(wall) > incoming.length():
			failures.append("Wall entry should redirect existing speed only")
		var tangent := wall.z
		for i in hz:
			wall = MovementMath.wallrun_step(wall, Vector3.RIGHT, (i + 1) * dt, t, dt)
		if not is_equal_approx(wall.z, tangent):
			failures.append("Repeated wall adhesion changed tangent speed")
	return failures
