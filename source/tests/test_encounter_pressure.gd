extends RefCounted
## Pure pressure and allocation checks for the combined suite.

func run() -> Array:
	var failures: Array = []
	for preset in 4:
		for flags in 8:
			var allowed := EncounterPlan.adaptive_allowed(bool(flags & 1), bool(flags & 2), bool(flags & 4), preset)
			if allowed != (flags == 0 and preset == 1):
				failures.append("Adaptive gate flags=%d preset=%d" % [flags, preset])
	if EncounterPlan.needs_recovery(1.0, 1.0, false) or EncounterPlan.needs_recovery(0.1, -1.0, true):
		failures.append("Healthy or incomplete snapshot altered seeded pacing")
	if not EncounterPlan.needs_recovery(0.3, 1.0, false) or not EncounterPlan.needs_recovery(1.0, 0.1, false):
		failures.append("Low HP and low ammunition should independently grant relief")
	var combat := CombatIntensity.new()
	for i in 6:
		combat.on_kill()
	if not EncounterPlan.needs_recovery(1.0, 1.0, combat.step(0.1) == CombatIntensity.PEAK):
		failures.append("Peak combat should open a recovery beat")
	for i in 40:
		combat.step(1.0)
	if EncounterPlan.needs_recovery(1.0, 1.0, combat.level() == CombatIntensity.PEAK):
		failures.append("Combat relief persisted after a long quiet stretch")
	for seed_id in [1, 42, 1337]:
		for depth in range(2, 96):
			var base := EncounterPlan.plan(seed_id, depth, depth, 6)
			var calm := EncounterPlan.plan(seed_id, depth, depth, 6, "", 1.0, false)
			var easy := EncounterPlan.plan(seed_id, depth, depth, 6, "", 1.0, true)
			if base != calm or ((depth % 2 != 0 or EncounterPlan.is_key_chunk(depth, 6)) and easy != base):
				failures.append("Changed baseline or peak at %d" % depth)
			elif depth % 2 == 0 and easy.want != base.want - 1:
				failures.append("Recovery was not a single slot at %d" % depth)
			var left := EncounterPlan.plan(seed_id, depth, depth, 6, "A", 1.0, true)
			var right := EncounterPlan.plan(seed_id, depth + 1, depth, 6, "B", 1.0, true)
			if left.want + right.want != easy.want or left.bounty_points + right.bounty_points != base.bounty_points:
				failures.append("Fork budget or bounty drift at %d" % depth)
			for plan: Dictionary in [left, right, easy]:
				if plan.want != plan.kinds.size() or plan.compact_slot >= plan.want or plan.bounty_slot >= plan.want:
					failures.append("Slot outside reduced team at %d" % depth)
			if easy.want < 1 or easy.kinds.count(&"heavy") * 2 > easy.want:
				failures.append("Recovery lost its light opener at %d" % depth)
			if not failures.is_empty():
				return failures
	# A different hall length can put its bounty on an even depth.
	if EncounterPlan.plan(42, 50, 50, 4) != EncounterPlan.plan(42, 50, 50, 4, "", 1.0, true):
		failures.append("Even-depth key room lost its seeded plan")
	return failures
