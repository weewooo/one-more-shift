extends RefCounted

func run() -> Array:
	var f: Array = []
	var scorer := SkillshotScorer.new()
	var clock := LocalTime.new()
	for row in [
		["ground_slide", ["slide_kick", "slide", "environment:electric"], "SLIDE KICK > ELECTRIC"],
		["under_press", ["slide_kick", "environment:press", "roller"], "SLIDE KICK > ROLLER"],
		["sweep_out", ["slide_kick", "environment:spikes"], "SLIDE KICK > SPIKES"],
		["swing_shift", ["kick", "airborne", "grapple", "environment:fan"], "GRAPPLE > KICK > FAN"],
		["high_wire", ["lash", "airborne", "apex", "environment:void"], "APEX > LASH > VOID"],
		["side_track", ["kick", "wallrun", "airborne", "environment:press"], "WALLRUN > KICK > PRESS"],
		["free_fall", ["kick", "airborne", "environment:hook"], "AIR > KICK > HOOK"],
		["human_cannon", ["kick", "dummy_collision", "environment:fan"], "KICK > DOMINO > FAN"],
		["return_ticket", ["lash", "kick", "environment:void"], "LASH > KICK > VOID"],
	]:
		scorer.reset()
		var hit := {"source": "hazard", "hazard_id": 23, "tags": row[1]}
		var result := scorer.score(hit, 0.0)
		if result.size() != 1 or result[0].id != row[0] or SkillshotScorer.cause(result[0]) != row[2]:
			f.append("chain %s got %s" % [row, result])
			continue
		var repeat := scorer.score(hit, 2.0)
		if repeat.size() != 1 or repeat[0].points >= result[0].points or scorer.highlight(clock, repeat[0], 10.0):
			f.append("repeat exploit %s" % row[0])
	scorer.reset()
	var blast := {"source": "explosion", "tags": ["kick", "barrel_kick", "environment:explosion"]}
	scorer.score(blast, 0.0)
	var captions := []
	for a in scorer.score(blast, 0.1):
		var cause := SkillshotScorer.cause(a)
		if not cause.is_empty():
			captions.append(cause)
	if captions != ["KICK > BARREL > EXPLOSION"]:
		f.append("stacked blast attribution %s" % [captions])
	var award := scorer.score({"source":"hazard", "tags":["kick", "grapple", "environment:electric"]}, 20.0)[0]
	if not scorer.highlight(clock, award, 20.0) or scorer.highlight(clock, award, 20.1):
		f.append("highlight threshold or cooldown")
	clock.tick(0.02)
	if clock.scale >= 1.0 or clock.scale <= scorer.set.local_scale:
		f.append("highlight ease")
	clock.tick(scorer.set.duration + clock.ease_time)
	if clock.scale != 1.0 or clock.has_effect(&"skillshot_finish"):
		f.append("local scale not restored")
	if not scorer.highlight(clock, award, 20.0 + scorer.set.cooldown):
		f.append("highlight did not rearm")
	clock.free()
	return f
