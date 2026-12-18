extends RefCounted
## Headless: chain multiplier cap, combo/window payload from the scorer, ComboWindow view states (hidden when no chain).

func _shot(tags: Array) -> Dictionary:
	return {"tags": tags, "player_shot": true}

func run() -> Array:
	var f: Array = []
	if absf(SkillshotScorer.multiplier(1) - 1.0) > 0.001 or absf(SkillshotScorer.multiplier(SkillshotScorer.MAX_CHAIN) - 2.0) > 0.001 \
			or absf(SkillshotScorer.multiplier(99) - 2.0) > 0.001:
		f.append("multiplier must run 1.0 .. 2.0 at the cap")
	var sc := SkillshotScorer.new()
	var styles := [["headshot"], ["wallrun"], ["slide"], ["grapple"], ["apex"], ["headshot", "target_airborne"]]
	var levels: Array = []
	for i in styles.size():
		var res := sc.score(_shot(styles[i]), i * 1.0)
		levels.append(int(res.back().get("combo", 0)) if not res.is_empty() else 0)
	if levels != [1, 2, 3, 4, 5, 5]:
		f.append("chain levels must climb to the cap: %s" % [levels])
	if sc.chain_state(5.5).x != 5 or sc.chain_state(20.0) != Vector2.ZERO:
		f.append("chain_state wrong: %s / %s" % [sc.chain_state(5.5), sc.chain_state(20.0)])
	var plain := sc.score(_shot([]), 7.0)
	if not plain.is_empty() or sc.chain_state(7.0).x != 0:
		f.append("a plain kill must break the chain")
	var v0 := ComboWindow.view(0, 3.0, 4.0)
	var v3 := ComboWindow.view(3, 2.0, 4.0)
	var v_end := ComboWindow.view(3, 0.0, 4.0)
	if v0["visible"] or v_end["visible"]:
		f.append("combo window must hide without a live chain")
	if not v3["visible"] or v3["text"] != "x1.50" or absf(float(v3["fill"]) - 0.5) > 0.01 or int(v3["pips"]) != 3:
		f.append("view(3, 2/4 s) wrong: %s" % [v3])
	if float(ComboWindow.view(1, 4.0, 4.0)["alpha"]) >= 1.0:
		f.append("a single style award shows only a dim hint")
	return f
