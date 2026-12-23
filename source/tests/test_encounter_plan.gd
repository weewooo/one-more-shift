extends RefCounted
## Headless: Endless escalation plan (EncounterPlan) is deterministic per seed and ramps count / roles / heavies by hall.

func run() -> Array:
	var f: Array = []
	var per := 6
	for depth in 100:
		var whole := EncounterPlan.plan(42, depth, depth, per)
		var total := 0
		var heavy_count := 0
		var targets := 0
		var points := 0
		for lane in ["A", "B"]:
			var part := EncounterPlan.plan(42, depth + 3 if lane == "B" else depth, depth, per, lane)
			total += part.want
			heavy_count += part.kinds.count(&"heavy")
			targets += int(part.bounty_slot >= 0)
			points += part.bounty_points
			if part.want < 1 or part.want != part.kinds.size() or part.bounty_slot >= part.want:
				f.append("invalid split encounter at depth %d" % depth)
		if targets != int(whole.hot) or points != whole.bounty_points:
			f.append("fork bounty mismatch at depth %d" % depth)
		if heavy_count != whole.kinds.count(&"heavy"):
			f.append("fork heavy count mismatch at depth %d" % depth)
		if total != whole.want:
			f.append("fork duplicates pressure at depth %d" % depth)
	if EncounterPlan.tier_for(1) != 0 or EncounterPlan.tier_for(3) != 0 or EncounterPlan.tier_for(4) != 1 or EncounterPlan.tier_for(8) != 1 or EncounterPlan.tier_for(9) != 2:
		f.append("tier thresholds 1-3 / 4-8 / 9+ wrong")
	var sums := [0, 0, 0]
	var n := [0, 0, 0]
	var heavy_dense_key := 0
	var key_dense := 0
	var hot_seen := 0
	var early_bad := 0
	for seed_ in [42, 1234, 99, 7]:
		for depth in range(2, 90):
			var idx := depth * 3
			var a := EncounterPlan.plan(seed_, idx, depth, per)
			var b := EncounterPlan.plan(seed_, idx, depth, per)
			if a != b:
				f.append("plan not deterministic seed %d depth %d" % [seed_, depth])
				return f
			var kinds: Array = a["kinds"]
			if kinds.size() != a["want"] or a["want"] < 2 or a["want"] > EncounterPlan.MAX_WANT:
				f.append("bad want %d" % a["want"])
			var heavies := kinds.count(&"heavy") + kinds.count(&"brute")   # a brute takes the place of a heavy
			if heavies > 2 or kinds.count(&"marksman") > 1:
				f.append("heavy/marksman cap broken depth %d" % depth)
			var t: int = a["tier"]
			sums[t] += a["want"]
			n[t] += 1
			if t == 0:
				for k in kinds:
					if k in [&"heavy", &"marksman", &"flanker", &"grenadier"]:
						early_bad += 1
			if t == 2 and EncounterPlan.is_key_chunk(depth, per):
				key_dense += 1
				if heavies == 2:
					heavy_dense_key += 1
			if a["hot"]:
				hot_seen += 1
				if a["bounty_slot"] < 0 or a["bounty_points"] <= 0:
					f.append("hot chunk without bounty")
			elif a["bounty_slot"] != -1:
				f.append("bounty outside a hot hall")
	if early_bad > 0:
		f.append("hall 1-3 must only field riflemen/shotgunners/rushers (%d offenders)" % early_bad)
	if not (float(sums[0]) / n[0] < float(sums[1]) / n[1] and float(sums[1]) / n[1] < float(sums[2]) / n[2]):
		f.append("average enemy count must grow per tier")
	if key_dense == 0 or heavy_dense_key != key_dense:
		f.append("dense key chunks need exactly 2 heavies (%d/%d)" % [heavy_dense_key, key_dense])
	if hot_seen == 0:
		f.append("no hot hall across 4 seeds")
	if EncounterPlan.plan(42, 5, 20, per) == EncounterPlan.plan(43, 5, 20, per) and EncounterPlan.plan(42, 6, 21, per) == EncounterPlan.plan(43, 6, 21, per):
		f.append("seed must change the plan")
	return f
