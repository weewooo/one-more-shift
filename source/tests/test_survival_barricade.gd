extends RefCounted

const Barricade := preload("res://game/modes/survival_barricade.gd")
const Breach := preload("res://game/modes/survival_breach.gd")
const Wave := preload("res://game/modes/survival_wave.gd")

func run() -> Array:
	var failures := []
	var gate := Barricade.new()
	var director := Breach.new()
	var duration: float = Wave.TUNE.repair_seconds
	if gate.work(true, duration):
		failures.append("intact barricade paid")
	gate.boards = 0
	if gate.work(true, duration * 0.6) or gate.work(false, duration) or gate.work(true, duration * 0.6):
		failures.append("released repair retained progress")
	gate.warning = true
	if gate.work(true, duration) or gate.progress != 0:
		failures.append("repair during breach")
	gate.warning = false
	gate.locked = duration
	if gate.work(true, duration):
		failures.append("repair during vault")
	gate.animate(duration)
	for i in 3:
		if not gate.work(true, duration):
			failures.append("valid held repair rejected")
	if gate.boards != 3 or gate.work(true, duration):
		failures.append("barricade limit")
	for i in 25:
		director.paid += director.next_reward()
	if director.paid != Wave.TUNE.repair_cap or director.next_reward() != 0:
		failures.append("repair cap bypass")
	director.begin()
	if director.next_reward() != Wave.TUNE.repair_points:
		failures.append("new round retained spent repair allowance")
	gate.free()
	return failures
