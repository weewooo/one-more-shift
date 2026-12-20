extends RefCounted

const Wave := preload("res://game/modes/survival_wave.gd")

func run() -> Array:
	var f := []
	var run := ArenaRun.new()
	run.survival = true
	run.points = 500
	if run.spend_points(-1) or run.spend_points(501) or not run.spend_points(250) or run.points != 250:
		f.append("survival spending")
	run.free()
	if Wave.quota(1, 1) >= Wave.quota(3, 1) or Wave.quota(1000, 2) != Wave.TUNE.quota_limit:
		f.append("survival quota")
	if Wave.limit(1) >= Wave.limit(50) or Wave.limit(500) > Wave.TUNE.active_limit or Wave.interval(1) <= Wave.interval(20):
		f.append("horde pacing")
	if not Wave.elite_wave(5) or Wave.elite_wave(4) or not Wave.elite_wave(10):
		f.append("elite schedule")
	var first := Wave.config(1, false)
	var later := Wave.config(10, false)
	if first.melee_range <= 0 or later.run_speed <= first.run_speed or later.melee_damage <= first.melee_damage or Wave.config(5, true).max_health <= first.max_health:
		f.append("infected stats")
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var mods := RunModifiers.new()
	for i in 200:
		var perk := Wave.perk(rng, mods)
		if perk.is_empty():
			break
		if perk.kind == "tradeoff" or perk.id in [&"heal_now", &"ammo_refill"]:
			f.append("unsuitable auto pickup")
		UpgradePool.apply(perk.id, mods)
	if not Wave.perk(rng, mods).is_empty():
		f.append("uncapped pickup")
	return f
