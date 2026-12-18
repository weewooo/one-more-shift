class_name TwoBoneIK
extends RefCounted
## Analytic two-bone IK (shoulder - elbow - wrist). Pure math, used by the first-person sleeves and testable headless.

## Elbow position for a chain rooted at `root` reaching `goal` with bone lengths `a` (upper) and `b` (lower).
## `pole` is a point the elbow bends toward. Out-of-reach goals straighten the chain toward the goal.
static func elbow(root: Vector3, goal: Vector3, a: float, b: float, pole: Vector3) -> Vector3:
	var to := goal - root
	var d := clampf(to.length(), 0.0001, a + b - 0.0001)
	var dir := to.normalized() if to.length_squared() > 0.0 else Vector3.FORWARD
	# law of cosines: distance from root along `dir` to the elbow's projection, and its height off the line
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var h := sqrt(maxf(a * a - x * x, 0.0))
	var bend := (pole - root) - dir * (pole - root).dot(dir)
	if bend.length_squared() < 1e-8:
		bend = dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	return root + dir * x + bend.normalized() * h
