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
	if Wave.runner(1, 3) or Wave.runner(2, 3) or not Wave.runner(3, 3) or not Wave.runner(5, 2):
		f.append("survival runner cadence")
	if Wave.config(4, false, true).role != &"infected_runner":
		f.append("runner template")
	var direct := Wave.payout({"player_shot": true, "tags": ["headshot"]}, false, true)
	var indirect := Wave.payout({"source": "hazard"}, false, true)
	if not direct.head or direct.assist or direct.value != 150 or not indirect.assist or indirect.value != 40:
		f.append("survival scoring")
	var special := Wave.payout({"source": "hazard", "tags": ["kick"]}, false, true)
	if special.assist or special.value != 175:
		f.append("kick finisher should outrank assist")
	var first := Wave.config(1, false)
	var later := Wave.config(10, false)
	if Wave.quota(1, 0.5) != 4 or Wave.quota(1, 2.0) != 4 or Wave.limit(1) != 3 or first.max_health != 48.0:
		f.append("opening round")
	for i in range(1, 11):
		var normal := Wave.config(i, false)
		if normal.max_health >= Wave.config(i + 1, false).max_health:
			f.append("health growth")
		for cfg in [normal, Wave.config(i, true), Wave.config(i, false, true)]:
			if cfg.weapon != &"claws" or cfg.fire_range > 0.0 or cfg.drop_weapon or cfg.melee_range <= 0.0:
				f.append("armed zombie")
	if first.melee_range <= 0 or later.run_speed <= first.run_speed or later.melee_damage <= first.melee_damage or Wave.config(5, true).max_health <= first.max_health:
		f.append("infected stats")
	if first.melee_damage < 12.0 or first.run_speed < 3.0 or first.vault_time > 1.4:
		f.append("opening attackers must move briskly and be a real threat")
	if Wave.payout({"kiln_tier":1}, false, false).value != 120 or Wave.payout({"kiln_tier":2}, false, false).value != 140:
		f.append("forged weapons must improve the kill payout")
	var timed := RunModifiers.new()
	timed.ammo_drop_mult = Wave.TUNE.ammo_scale
	Wave.set_boost(timed, &"kick_force")
	if timed.kick_force_mult <= 1.0 or Wave.TUNE.boost_seconds != 30.0:
		f.append("Steel Toe must be an active 30-second perk")
	Wave.set_boost(timed, &"reload")
	if timed.kick_force_mult != 1.0 or timed.reload_speed_mult <= 1.0:
		f.append("exclusive boost must clear the previous perk")
	Wave.set_boost(timed, &"")
	if not timed.taken.is_empty() or timed.reload_speed_mult != 1.0 or timed.ammo_drop_mult != Wave.TUNE.ammo_scale:
		f.append("perk expiration must preserve base scarcity")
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
