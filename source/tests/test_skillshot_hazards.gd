extends RefCounted
## Pure scoring checks. The integration suite separately exercises collisions and Launch tag propagation.

func _hit(kind: String, instance: int, actions: Array) -> Dictionary:
	var tags := actions.duplicate()
	if kind == "roller":
		tags.append("roller")
		kind = "press"
	tags.append("environment:" + kind)
	return {"source": "hazard", "environment": kind, "hazard_id": instance, "tags": tags}

func run() -> Array:
	var failures := []
	var scorer := SkillshotScorer.new()
	var pair := ["lash", "kick", "pull_kick"]
	for row in [
		["spikes", [], "spike_rack", 60, 1],
		["spikes", ["lash"], "corkboard", 90, 2],
		["spikes", ["kick"], "spike_dinner", 100, 2],
		["spikes", pair, "pin_finish", 340, 3],
		["spikes", ["kick", "lash"], "corkboard", 90, 2],
		["electric", ["kick"], "live_wire", 145, 2],
		["electric", pair, "ground_fault", 360, 3],
		["live_wire", pair, "ground_fault", 360, 3],
		["press", [], "flat_pack", 110, 1],
		["press", ["lash"], "flat_pack", 155, 2],
		["press", ["kick", "press_timed"], "clockwork", 170, 2],
		["press", pair + ["press_timed"], "press_finish", 400, 3],
		["roller", [], "scrap_feed", 95, 1],
		["roller", ["kick"], "scrap_feed", 155, 2],
		["roller", pair + ["press_timed", "slide_kick"], "scrap_finish", 380, 3],
		["fan", [], "cross_breeze", 100, 1],
		["fan", ["lash"], "cross_breeze", 145, 2],
		["fan", ["kick"], "meat_grinder", 165, 2],
		["fan", ["kick", "prop_impact"], "bank_shot", 130, 3],
		["fan", pair, "air_mail", 330, 3],
	]:
		scorer.reset()
		var hit := _hit(row[0], 10, row[1])
		var before := hit.duplicate(true)
		var awards := scorer.score(hit, 0.0)
		if awards.size() != 1 or awards[0].id != row[2] or awards[0].points != row[3] \
				or awards[0].get("stage") != row[4] or awards[0].get("environment") != row[0] or before != hit:
			failures.append("Wrong or duplicate trap payout %s: %s" % [row, awards])

	scorer.reset()
	var spike := _hit("spikes", 101, pair)
	var expected := [340, 204, 122, 85]
	for i in expected.size():
		var result := scorer.score(spike, 2.0 * i)
		if result.size() != 1 or result[0].points != expected[i] or result[0].get("trap_repeats") != i:
			failures.append("Same trap repetition %d: %s" % [i, result])
	if scorer.score(_hit("spikes", 102, pair), 8.0)[0].points != 340:
		failures.append("A second physical trap inherited a penalty")
	if scorer.score(spike, 14.1)[0].points != 340:
		failures.append("Trap payout did not recover after eight seconds")
	if scorer.score(_hit("spikes", 101, ["kick"]), 16.1)[0].points != 60:
		failures.append("Changing the move at the same trap bypassed the penalty")
	if SkillshotScorer.new().score(spike, 16.1)[0].points != 340:
		failures.append("A second player inherited the trap history")

	scorer.reset()
	var push := PushScorer.new()
	var states: Array[WeaponState] = [WeaponState.new(load("res://game/data/weapons/pump.tres"), 0)]
	var carry: Array[float] = [0.0]
	var points := [340, 563, 855]
	for i in 3:
		var result := scorer.score(_hit(["spikes", "electric", "roller"][i], i + 1, pair), float(i))
		if result.size() != 1 or result[0].points != points[i] or result[0].get("multi") != i + 1 \
				or result[0].get("variety") != (i > 0) or result[0].get("combo") != i + 1:
			failures.append("Variety or multi-kill payout %d: %s" % [i, result])
			continue
		push.add_points(result[0].points)
		AmmoReward.give(states, carry, result[0].points)
	if push.chain != 3 or push.score != 1985 or states[0].reserve != mini(35, states[0].def.reserve_max):
		failures.append("Three finishers must pay exactly three Push and ammunition awards")
	scorer.reset()
	var bounty := scorer.score(_hit("press", 33, pair + ["bounty"]), 0.0)
	if bounty.size() != 2 or not bounty.any(func(a: Dictionary) -> bool: return a.id == &"bounty_hunter"):
		failures.append("The independent bounty was lost or duplicated")
	return failures
