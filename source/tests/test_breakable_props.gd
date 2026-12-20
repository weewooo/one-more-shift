extends RefCounted

const Insulator := preload("res://game/world/hazards/relay_insulator.gd")

func run() -> Array:
	var failures: Array = []
	var part := Insulator.new()
	if part.apply_hit(0.0) or part.broken:
		failures.append("Zero damage broke a relay")
	if not part.apply_hit(1.0) or part.visible or part.collision_layer != 0:
		failures.append("Breaking a relay must remove its mesh and collision together")
	if part.apply_hit(10.0):
		failures.append("A second pellet broke a relay twice")
	part.free()
	return failures
