extends RefCounted
## Headless logic: landing strength curve is monotonic and gated, Verlet rope keeps pinned ends and sags when slack.

func _strength(t: MovementTuning, v: float) -> float:
	return pow(clampf((v - t.landing_min_speed) / (t.landing_full_speed - t.landing_min_speed), 0.0, 1.0), t.landing_curve)

func run() -> Array:
	var f: Array = []
	var t: MovementTuning = load("res://game/data/default_movement.tres")
	if _strength(t, t.landing_min_speed) != 0.0 or absf(_strength(t, t.landing_full_speed) - 1.0) > 0.001:
		f.append("landing curve endpoints")
	if not (_strength(t, 8.0) < _strength(t, 12.0) and _strength(t, 12.0) < _strength(t, 18.0)):
		f.append("landing curve must grow with fall speed")
	if _strength(t, 10.0) >= (10.0 - t.landing_min_speed) / (t.landing_full_speed - t.landing_min_speed):
		f.append("landing curve must stay subtle for small drops")
	var rope := RopeVisual.new()
	var a := Vector3(0, 5, 0)
	var b := Vector3(8, 5, 0)
	for i in 120:
		rope._simulate(a, b, 1.5, 1.0 / 60.0)
	var mid: Vector3 = rope._pts[RopeVisual.SEGMENTS / 2]
	if rope._pts[0] != a or rope._pts[RopeVisual.SEGMENTS] != b:
		f.append("rope ends must stay pinned")
	if mid.y > 4.2:
		f.append("slack rope must sag, mid y=%.2f" % mid.y)
	for i in 120:
		rope._simulate(a, b, 0.0, 1.0 / 60.0)
	if absf(rope._pts[RopeVisual.SEGMENTS / 2].y - 5.0) > 0.15:
		f.append("taut rope must straighten, mid y=%.2f" % rope._pts[RopeVisual.SEGMENTS / 2].y)
	rope.free()
	return f
