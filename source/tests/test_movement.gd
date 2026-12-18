extends RefCounted
## Headless logic: MovementTuning sanity and simulated acceleration (pure math, no physics world).

func _sim(t: MovementTuning, speed: float, steps: int) -> float:
	var v := Vector3.ZERO
	var dt := 1.0 / 120.0
	for i in steps:
		v = Locomotion.step_velocity(v, true, Vector3.FORWARD, speed, false, t, dt)
	return Vector2(v.x, v.z).length()

func run() -> Array:
	var f: Array = []
	var t: MovementTuning = load("res://game/data/default_movement.tres")
	if t == null:
		return ["default_movement.tres failed to load"]
	if not (t.crouch_speed < t.walk_speed and t.walk_speed < t.sprint_speed):
		f.append("speed ordering crouch<walk<sprint violated")
	if t.walk_speed < 3.0 or t.sprint_speed > 14.0:
		f.append("speeds out of sane range")
	if t.jump_velocity <= 0.0 or t.gravity <= 0.0:
		f.append("jump/gravity must be positive")
	var jump_h := t.jump_velocity * t.jump_velocity / (2.0 * t.gravity)
	if jump_h < 0.6 or jump_h > 2.0:
		f.append("jump height %.2f unreasonable" % jump_h)
	var w := _sim(t, Locomotion.target_speed(t, false, false), 120)
	var s := _sim(t, Locomotion.target_speed(t, true, false), 120)
	var c := _sim(t, Locomotion.target_speed(t, false, true), 120)
	if not (s > w and w > c):
		f.append("sim speeds sprint %.2f walk %.2f crouch %.2f not ordered" % [s, w, c])
	if absf(w - t.walk_speed) > 0.05 or absf(s - t.sprint_speed) > 0.05:
		f.append("sim does not converge to target speed")
	# friction stops the player
	var v := Vector3(5, 0, 0)
	for i in 240:
		v = Locomotion.step_velocity(v, true, Vector3.ZERO, 0.0, false, t, 1.0 / 120.0)
	if v.length() > 0.01:
		f.append("friction does not stop (%.3f)" % v.length())
	# jump + air: gravity pulls down, momentum kept (no friction in air)
	var a := Locomotion.step_velocity(Vector3(6, 0, 0), true, Vector3.ZERO, 0.0, true, t, 1.0 / 120.0)
	if a.y <= 0.0 or a.x < 5.9:
		f.append("jump must set up-velocity and keep horizontal momentum")
	var air := Locomotion.step_velocity(Vector3(6, 3, 0), false, Vector3.ZERO, 0.0, false, t, 1.0 / 120.0)
	if air.y >= 3.0 or absf(air.x - 6.0) > 0.001:
		f.append("air step wrong")
	return f
