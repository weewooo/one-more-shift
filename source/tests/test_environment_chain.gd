extends RefCounted

func run() -> Array:
	var failures: Array = []
	for action in ["kick", "slide_kick"]:
		var tags := [action, "airborne"]
		var passed := Launch.merge_tags(tags, ["dummy_collision"])
		if not Launch.can_chain(tags) or Launch.can_chain(passed) or Launch.can_chain(tags + ["domino_sent"]):
			failures.append("Domino must transfer exactly once per flight")
		var awards := SkillshotScorer.new().score({"source": "impact", "tags": passed}, 0.0)
		if awards.filter(func(a): return a.id == &"domino").size() != 1:
			failures.append("The secondary enemy must earn one Domino")
	if Launch.can_chain(["lash"]) or Launch.can_chain(["environment:explosion"]):
		failures.append("Unrelated launches must not trigger Domino")
	var gun := WeaponState.new(load("res://game/data/weapons/revolver.tres"), 0)
	var states: Array[WeaponState] = [gun]
	if AmmoDrop.drop_chance(states, &"rifleman", true) != 1.0:
		failures.append("The last magazine must guarantee a fresh drop")
	gun.reserve = gun.mag_cap()
	var low := AmmoDrop.drop_chance(states, &"rifleman", false)
	gun.reserve = gun.def.reserve_max
	var full := AmmoDrop.drop_chance(states, &"rifleman", false)
	if not (0.0 < full and full < low and low < 1.0):
		failures.append("Drop chance must taper as reserves fill")
	if AmmoDrop.drop_chance(states, &"heavy", false) <= full or AmmoDrop.drop_chance(states, &"rifleman", true) >= full:
		failures.append("Heavy kills and nearby cases must influence drop chance")
	return failures
