extends RefCounted

func run() -> Array:
	var failures: Array = []
	var t := MovementTuning.new()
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
