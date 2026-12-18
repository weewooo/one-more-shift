extends RefCounted

func run() -> Array:
	var f := []
	var scorer := SkillshotScorer.new()
	var a := {"tags": ["headshot"], "player_shot": true}
	var b := {"tags": ["kick", "environment:spikes"]}
	scorer.score(a, 0)
	var link := scorer.score(b, 2)
	if link.size() != 1 or link[0].points != 125 or link[0].chain != 2:
		f.append("second distinct style should earn +25%")
	if scorer.score(a, 4).back().get("chain") != 3:
		f.append("third distinct link should earn +50%")
	if scorer.score(a, 6).back().has("chain"):
		f.append("same style must break chain")
	if scorer.score(b, 11).back().has("chain"):
		f.append("expired chain")
	scorer.reset()
	if scorer.score(a, 12).back().has("chain"):
		f.append("reset must clear chain")
	for kicked in [false, true]:
		scorer.reset()
		var result := scorer.score({"tags": ["environment:explosion", "barrel_kick" if kicked else "kick"]}, 0.0)
		if result.any(func(award: Dictionary) -> bool: return award.id == &"special_delivery") != kicked:
			f.append("Special Delivery requires a kicked barrel")
	return f
