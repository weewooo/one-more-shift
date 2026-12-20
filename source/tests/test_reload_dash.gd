extends RefCounted

func run() -> Array:
	var failures: Array = []
	var t := MovementTuning.new()
	for speed: float in [0.0, t.walk_speed, t.sprint_speed, t.roll_carry_limit]:
		var expected := t.roll_distance + speed * Locomotion.ROLL_TIME * t.roll_carry
		for hz: int in [60, 120, 240]:
			var steps := roundi(hz * Locomotion.ROLL_TIME)
			var last := 0.0
			var velocity := INF
			for i in range(1, steps + 1):
				var travel := Locomotion.roll_travel(t, speed, float(i) / steps)
				var next := (travel - last) * hz
				if next < 0.0 or next > velocity + 0.001:
					failures.append("Reload roll accelerated during recovery")
				last = travel
				velocity = next
			if not is_equal_approx(last, expected) or absf(velocity - speed) > 0.05:
				failures.append("Unexpected roll distance or exit speed at %d Hz" % hz)
	if Locomotion.roll_travel(t, t.sprint_speed, 1.0) < t.sprint_speed * Locomotion.ROLL_TIME + 2.0:
		failures.append("Sprint roll should gain at least two metres over sprinting")
	return failures
