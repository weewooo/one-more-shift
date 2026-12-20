extends RefCounted

const Pose := preload("res://game/enemies/hazard_pose.gd")

func run() -> Array:
	var failures := []
	for kind: String in ["live_wire", "electric", "fan", "press", "roller", "spikes", "hook", "void"]:
		var moving := false
		for row in EnemyRig.PARTS:
			var bone := String(row[0])
			for i in range(-1, 102):
				var t := i * 0.01
				var v := EnemyPhysical.finish_spin(kind, bone, t)
				moving = moving or not v.is_zero_approx()
				if not v.is_finite() or v.length() > 1.801:
					failures.append("%s %s exceeded angular drive budget" % [kind, bone])
					break
				if (i < 0 or i >= 100 or bone == "Hips") and not v.is_zero_approx():
					failures.append("%s %s leaked after release or drove the root" % [kind, bone])
					break
		if not moving:
			failures.append(kind + " lost all pose channels")
	var previous := 2.0
	for i in Pose.SHOCK_START.size():
		var t: float = Pose.SHOCK_START[i] + 0.035
		var strength := Pose.pulse_scale(t)
		if Pose.pulse_index(t) != i or strength <= 0.0 or strength >= previous:
			failures.append("conduction beat did not decay at " + str(i))
		previous = strength
		var torso := EnemyPhysical.finish_spin("live_wire", "Spine2", t)
		var left := EnemyPhysical.finish_spin("electric", "LeftArm", t)
		var right := EnemyPhysical.finish_spin("electric", "RightArm", t)
		if torso.x <= 0.0 or left.z >= 0.0 or not is_equal_approx(left.z, -right.z):
			failures.append("electric arch and spreading shoulders out of sync at " + str(i))
	if Pose.pulse_scale(0.9) != 0.0 or Pose.spin("electric", "Spine2", 0.9).x >= 0.0:
		failures.append("electric release missing or still arcing")
	if Pose.spin("fan", "Spine2", 0.1).y <= 1.0 or Pose.spin("fan", "RightArm", 0.1).x >= 0.0:
		failures.append("fan lost its leading shoulder")
	if Pose.spin("press", "Spine2", 0.1).x >= 0.0 or Pose.spin("press", "RightUpLeg", 0.1).x <= 0.0:
		failures.append("press no longer folds the upper body and thighs together")
	if Pose.spin("spikes", "Head", 0.1).x <= 0.0 or Pose.spin("spikes", "Head", 0.65).x >= 0.0:
		failures.append("spike catch no longer yields to gravity")
	if not Pose.spin("unknown", "LeftArm", 0.12).is_zero_approx():
		failures.append("unrelated damage received a hazard pose")
	return failures
