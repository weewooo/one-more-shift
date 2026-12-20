extends RefCounted

const Arcs := preload("res://game/fx/electric_execution.gd")
const Pose := preload("res://game/enemies/hazard_pose.gd")
const Shock := preload("res://game/world/hazards/shock_response.gd")

func run() -> Array:
	var failures: Array = []
	# An arc remains pinned at both ends while its inner shape changes.
	var a := Vector3(-0.15, 0.38, 0.02)
	var b := Vector3(0.23, -0.07, 0.03)
	var shift := Vector3(0.0, 0.8, -1.05)
	for count in [4, 7, 11]:
		var points := Arcs.path(a, b, Vector3.RIGHT, 1, 4, count)
		var changed := Arcs.path(a, b, Vector3.RIGHT, 2, 4, count)
		var moved := Arcs.path(a+shift, b+shift, Vector3.RIGHT, 1, 4, count)
		if points.size() != count+1 or points[0] != a or points[-1] != b or points == changed:
			failures.append("conduction endpoints and local phase")
		for i in points.size():
			if not points[i].is_finite() or not (points[i] + shift).is_equal_approx(moved[i]):
				failures.append("conduction moved away from its limb")
	for i in Pose.SHOCK_START.size():
		var onset: float = Pose.SHOCK_START[i]
		var crest := onset + 0.04
		if Pose.pulse_index(crest) != i or Arcs.intensity(crest, false) <= Arcs.intensity(onset, false):
			failures.append("electric light and body contraction %d diverged" % i)
	var previous := 1.0
	for i in 121:
		var reduced := Arcs.intensity(float(i) / 120, true)
		if reduced > previous or reduced > 0.33 or reduced < 0:
			failures.append("reduced electricity must never pulse")
		previous = reduced
	if previous > 0.001 or Arcs.intensity(1.0, false) > 0.001:
		failures.append("electrical light left on after release")
	var owner := Node3D.new()
	var parts: Array = []
	for i in 6:
		var part := Node3D.new()
		owner.add_child(part)
		parts.append(part)
	for reduced in [true, false]:
		var fx := Arcs.new()
		owner.add_child(fx)
		fx.setup(parts[1], parts[0], parts, null, Vector3.ZERO, null, not reduced, reduced)
		if fx._light != null or fx._links.size() != 4:
			failures.append("reduced or low-quality light budget")
	var before := Shock._rendering
	var response := Shock.new()
	response._owns_slot = true
	Shock._rendering += 1
	response._exit_tree()
	response._exit_tree()
	if Shock._rendering != before:
		failures.append("shock slot retirement must be idempotent")
	response.free()
	owner.free()
	return failures
