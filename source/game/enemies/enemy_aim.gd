extends RefCounted
## Where a human thinks a moving target is (pure). The estimate trails the real position by `delay` seconds and is only partly
## corrected by leading. A standing or hovering target is found exactly, a fast swinger is missed by metres.
var spot := Vector3.ZERO
var speed := Vector3.ZERO
var _last := Vector3.INF

func reset() -> void:
	_last = Vector3.INF

func tick(dt: float, target: Vector3, delay: float) -> void:
	if not _last.is_finite() or _last.distance_to(target) > maxf(3.0, 60.0 * dt):
		spot = target
		speed = Vector3.ZERO
	elif dt > 0.0:
		speed = speed.lerp((target - _last) / dt, 1.0 - exp(-dt / maxf(delay, 0.01)))
		spot = spot.lerp(target, 1.0 - exp(-dt / maxf(delay, 0.01)))
	_last = target

func point(delay: float, lead: float) -> Vector3:
	return spot + speed * delay * lead

func rebase(d: Vector3) -> void:
	spot -= d
	if _last.is_finite():
		_last -= d
