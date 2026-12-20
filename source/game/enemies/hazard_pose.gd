extends RefCounted
## Angular velocity targets in the victim's current shoulder frame. The simulator
## owns joint limits, translation, scale, the struck pin and velocity interpolation.
## All channels share a normalized local clock. No timers or bone transforms.
const SHOCK_START := [0.0, 0.194, 0.366, 0.536, 0.706]

static func pulse_index(progress: float) -> int:
	for i in range(SHOCK_START.size() - 1, 0, -1):
		if progress >= SHOCK_START[i]:
			return i
	return 0

## The conduction ribbons read these same beats. No pulse across the release.
static func pulse_scale(progress: float) -> float:
	var i := pulse_index(progress)
	var t: float = progress - SHOCK_START[i]
	var attack := smoothstep(0.0, 0.035, t)
	var decay := 1.0 - smoothstep(0.043, 0.137, t)
	return (1.0 - 0.11 * i) * attack * decay

static func spin(kind: String, limb: String, progress: float) -> Vector3:
	if progress < 0.0 or progress >= 1.0 or not is_finite(progress):
		return Vector3.ZERO
	var side := -1.0 if limb.begins_with("Left") else 1.0
	var part := limb.trim_prefix("Left").trim_prefix("Right")
	var t := progress
	var release := 1.0 - smoothstep(0.70, 1.0, t)
	var wind := 1.0 - smoothstep(0.14, 0.62, t)
	var counter := smoothstep(0.28, 0.61, t) * release
	var v := Vector3.ZERO
	match kind:
		"electric", "live_wire":
			v = _shock(part, side, t)
		"press":
			# Chin and knees fold together, elbows flare then come back in.
			match part:
				"Spine", "Spine2": v = Vector3(-1.04 * wind + 0.21 * counter, 0.0, 0.0)
				"Head": v = Vector3(-1.21 * wind, 0.0, 0.19 * wind)
				"Arm": v = Vector3(-0.49 * wind, 0.0, side * (1.37 * wind - 0.72 * counter))
				"ForeArm": v = Vector3(1.19 * wind, -side * 0.42 * wind, -side * counter)
				"UpLeg": v = Vector3(1.22 * wind, 0.0, 0.42 * side * wind)
				"Leg": v = Vector3(-1.42 * wind + 0.29 * counter, 0.0, 0.0)
		"roller":
			# Alternate the knees, then draw both elbows tight against the ribs.
			var draw_in := wind if side > 0 else 1.0 - smoothstep(0.36, 0.79, t)
			match part:
				"Spine2", "Head": v = Vector3(-0.9 * wind, 0.41 * counter, 0.0)
				"Arm", "ForeArm": v = Vector3(0.97 * draw_in, 0.0, -side * 0.75 * counter)
				"UpLeg": v = Vector3(1.05 * draw_in, 0.0, 0.23 * side * draw_in)
				"Leg": v = Vector3(-1.39 * draw_in, 0.0, 0.0)
		"fan":
			# One shoulder leads the spiral. The trailing wrist and opposite
			# knee whip around after the disc's existing ejection impulse.
			match part:
				"Spine", "Spine2": v = Vector3(0.22 * wind, 1.24 * wind, -0.51 * counter)
				"Head": v = Vector3(0.42 * wind, -0.89 * wind + counter, 0.0)
				"Arm": v = Vector3(-side * wind, 0.93 * wind, side * 0.89 * release)
				"ForeArm": v = Vector3(side * (0.65 * wind - counter), 1.12 * counter, 0.0)
				"UpLeg": v = Vector3(side * 0.83 * wind, -0.56 * wind, 0.41 * side * release)
				"Leg": v = Vector3(-side * counter, -0.58 * counter, 0.0)
		"spikes", "hook":
			# A brief catch, then gravity takes over. Never drive the joint
			# itself or try to prop up the hanging body against the wall.
			var recoil := 1.0 - smoothstep(0.08, 0.47, t)
			match part:
				"Head": v.x = 0.49 * recoil - 0.42 * counter
				"Spine2": v.x = 0.31 * recoil - 0.28 * counter
				"Arm": v = Vector3(0.79 * recoil, 0.0, side * (0.72 * recoil - 0.35 * counter))
				"ForeArm": v.x = 0.8 * recoil - 0.49 * counter
				"UpLeg": v.x = side * 0.53 * recoil
		"void":
			# Reach past the lip, then bicycle as the centre of mass falls.
			match part:
				"Arm": v = Vector3(-0.8, 0.0, side) * release
				"ForeArm": v = Vector3(0.48 * counter, 0.0, 0.65 * side * wind)
				"Spine2": v.x = -0.8 * wind
				"Leg", "UpLeg": v.x = side * sin(t * TAU + (0.9 if part == "Leg" else 0.0)) * release
	return v.limit_length(1.8)

static func _shock(part: String, side: float, t: float) -> Vector3:
	# Open the shoulders and arch the spine together, out of phase with
	# elbows and knees. Each electrical pulse shortens the contraction.
	var arch := 1.0 - smoothstep(0.12, 0.39, t)
	var beat := pulse_scale(t)
	var relax := smoothstep(0.72, 0.85, t) * (1.0 - smoothstep(0.86, 1.0, t))
	var clench := beat - 0.38 * pulse_scale(t - 0.084)
	var twist := beat if pulse_index(t) % 2 == 0 else -beat
	match part:
		"Spine": return Vector3(0.31 * arch + 0.72 * clench - 0.5 * relax, 0.0, 0.0)
		"Spine2": return Vector3(0.52 * arch + 0.99 * clench - 0.98 * relax, 0.29 * twist, 0.0)
		"Head": return Vector3(0.42 * arch + 1.08 * clench - 0.78 * relax, 0.0, -0.59 * twist)
		"Arm": return Vector3(-0.52 * clench, side * 0.38 * twist, side * (0.81 * arch + 1.18 * clench - 1.14 * relax))
		"ForeArm": return Vector3(1.38 * clench - 0.52 * relax, side * 0.53 * twist, -side * 0.86 * beat)
		"UpLeg": return Vector3(0.56 * clench + 0.42 * side * twist, 0.0, 0.18 * side * arch)
		"Leg": return Vector3(-0.81 * clench + side * 0.28 * twist, 0.0, 0.0)
	return Vector3.ZERO
