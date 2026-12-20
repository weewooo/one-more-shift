extends RefCounted

const Guard := preload("res://game/world/hazards/soft_boundary.gd")

func run() -> Array:
	var failures := []
	var guard := Guard.new()
	var hp := Damageable.new()
	guard.tick(4.9, true, hp)
	if not hp.alive or not guard.warning.visible or not guard.warning.text.ends_with("1 s"):
		failures.append("last second should be survivable")
	guard.tick(0.1, false, hp)
	if guard.warning.visible or guard.remaining != 5.0:
		failures.append("return must cancel countdown")
	guard.tick(5.0, true, hp)
	if hp.alive:
		failures.append("timeout must deal lethal damage")
	guard.warning.free()
	guard.free()
	hp.free()
	return failures
