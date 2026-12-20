extends RefCounted

const Gait := preload("res://game/player/kick_gait.gd")

func run() -> Array:
	var failures := []
	for normal in [Vector3.UP, Vector3(0, 0.93, 0.35).normalized(), Vector3(0.35, 0.93, 0).normalized()]:
		var aligned := Gait.frame(Vector3.FORWARD, normal)
		if not aligned.z.is_equal_approx(normal) or not is_equal_approx(aligned.determinant(), 1.0):
			failures.append("Sole must follow ground without mirroring")
	for stride: float in [1.50, 1.90, 2.50]:
		var reach := 0.23
		var plant := 2.0 * reach / stride
		for i in 12:
			var phase := plant * i / 12.0
			var boot := Gait.stride(phase, plant)
			if not is_equal_approx(stride * phase + reach * boot.x, reach) or boot.y > 0.001:
				failures.append("Stance moved with the camera")
		if not Gait.stride(0, plant).is_equal_approx(Gait.stride(2, plant)) or Gait.stride(1, plant).y < 0.8:
			failures.append("Step discontinuity or missing swing")
	if ViewChoreo.kick_leg(ViewChoreo.KICK_CONTACT).x < 1.0:
		failures.append("Kicking leg arrives late")
	return failures
