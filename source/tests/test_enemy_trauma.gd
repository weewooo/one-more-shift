extends RefCounted

const Trauma := preload("res://game/enemies/enemy_trauma.gd")

func run() -> Array:
	var failures := []
	var trauma := Trauma.new()
	var limit := EnemyConfig.new().trauma_threshold
	if trauma.advance("LeftLeg", 67.0, limit) != 1 or trauma.advance("RightLeg", 67.0, limit) != 1:
		failures.append("opposite legs shared hit history")
	if trauma.advance("LeftUpLeg", 67.0, limit) != 3:
		failures.append("repeated rifle hits did not accumulate")
	for stage in [1, 2, 2, 3]:
		if trauma.advance("RightForeArm", 20.0, limit) != stage:
			failures.append("incorrect SMG wound stage")
	if trauma.advance("RightArm", 20.0, limit) != 3 or trauma.advance("Head", 20.0, limit) != 1:
		failures.append("arm history leaked into head or reset")
	if trauma.advance("LeftArm", 0.0, limit) != 0:
		failures.append("zero damage advanced wound")
	var sphere := Trauma.exit_distance(Vector3(0, 0, 0.13), Vector3.FORWARD, 0.13, 0.0)
	var cap := Trauma.exit_distance(Vector3(0, 0.22, 0), Vector3.DOWN, 0.07, 0.15)
	var side := Trauma.exit_distance(Vector3(-0.07, 0.08, 0), Vector3.RIGHT, 0.07, 0.15)
	var miss := Trauma.exit_distance(Vector3(0.25, 0.05, 0), Vector3.FORWARD, 0.07, 0.15)
	if not is_equal_approx(sphere, 0.26) or not is_equal_approx(cap, 0.44) or not is_equal_approx(side, 0.14) or miss > 0.0:
		failures.append("wound exit does not follow struck collider")
	return failures
