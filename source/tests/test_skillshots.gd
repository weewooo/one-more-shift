extends RefCounted
## Headless logic for T3.6: tag combos -> awards, stacking, anti-farm decay, ammo reward caps, def data sanity.

func _info(tags: Array, extra := {}) -> Dictionary:
	var d := {"tags": tags}
	d.merge(extra, true)
	return d

func _ids(awards: Array[Dictionary]) -> Array:
	return awards.map(func(a: Dictionary) -> String: return str(a["id"]))

func run() -> Array:
	var f: Array = []
	var set := load(SkillshotScorer.SET_PATH) as SkillshotSet
	if set == null or set.defs.size() < 16:
		return ["skillshot set missing or fewer than 16 awards"]
	var seen := {}
	for d in set.defs:
		if d.display_name == "" or d.points <= 0 or seen.has(d.id):
			f.append("bad or duplicate def %s" % d.id)
		seen[d.id] = true
		if d.points_for(99) < 1 or d.points_for(99) > d.points:
			f.append("%s: decayed points out of range" % d.id)
	var rev: WeaponDef = load("res://game/data/weapons/revolver.tres")
	# single awards from tag combos
	var cases := [
		["dome_shot", _info(["headshot"], {"player_shot": true})],
		["skeet", _info(["headshot", "target_airborne"], {"player_shot": true})],
		["wall_dancer", _info(["wallrun"], {"player_shot": true})],
		["tether_kill", _info(["grapple"], {"player_shot": true})],
		["low_rider", _info(["slide"], {"player_shot": true})],
		["reel_and_deal", _info(["lash", "target_airborne"], {"player_shot": true})],
		["spike_dinner", _info(["kick", "environment:spikes"])],
		["brick_hello", _info(["kick", "environment:wall"])],
		["fireworks", _info(["environment:explosion"])],
		["slide_tackle", _info(["slide_kick"], {"source": "slide_kick"})],
		["final_word", _info([], {"player_shot": true, "last_bullet": true})],
		["far_sight", _info(["headshot"], {"player_shot": true, "weapon": rev, "distance": 40.0})],
		["zenith", _info(["apex"], {"player_shot": true})],
		["window_shopping", _info(["kick", "environment:glass"])],
		["hung_out_to_dry", _info(["lash", "environment:hook"])],
		["pane_crasher", _info(["glass_jump"], {"player_shot": true})],
		["shard_aftermath", _info(["glass_breach"], {"player_shot": true})],
		["zenith", _info(["mantle"], {"source": "kick"})],
		["domino", _info(["dummy_collision"])],
		["pull_and_punt", _info(["lash", "kick"], {"source": "kick"})],
		["drop_kick", _info(["kick", "airborne"], {"source": "kick"})],
		["pendulum", _info(["grapple", "kick"], {"source": "kick"})],
		["live_wire", _info(["kick", "environment:electric"])],
		["cross_breeze", _info(["environment:fan"], {"source": "hazard"})],
		["meat_grinder", _info(["kick", "environment:fan"], {"source": "hazard"})],
		["yard_sale", _info(["environment:prop"])],
		["yard_sale", _info(["lash", "prop_impact", "prop_heavy"], {"source": "prop"})],
		["point_blank", _info([], {"player_shot": true, "distance": 1.5})],
		["second_wind", _info(["low_health"], {"player_shot": true})],
		["bounty_hunter", _info(["bounty"], {"player_shot": true})],
		["stampede", _info(["kick", "overdrive"], {"source": "kick"})],
	]
	for c in cases:
		var sc := SkillshotScorer.new(set)
		var ids := _ids(sc.score(c[1], 0.0))
		if not ids.has(c[0]):
			f.append("tags %s should give %s, got %s" % [c[1]["tags"], c[0], ids])
	# negatives
	var sc2 := SkillshotScorer.new(set)
	if _ids(sc2.score(_info(["prop_impact"], {"player_shot": true}), 0.0)).has("yard_sale"):
		f.append("A shot after a nonlethal prop hit must not pay Yard Sale")
	sc2.reset()
	if not sc2.score(_info([], {"player_shot": true}), 0.0).is_empty():
		f.append("a plain body-shot kill must not award anything")
	if _ids(sc2.score(_info(["headshot"], {"player_shot": true, "weapon": rev, "distance": 20.0}), 100.0)).has("far_sight"):
		f.append("20 m headshot is not far sight")
	var pump: WeaponDef = load("res://game/data/weapons/pump.tres")
	if _ids(SkillshotScorer.new(set).score(_info(["headshot"], {"player_shot": true, "weapon": pump, "distance": 50.0}), 0.0)).has("far_sight"):
		f.append("far sight is revolver-only")
	if _ids(SkillshotScorer.new(set).score(_info(["wallrun", "environment:spikes", "lash"]), 0.0)).has("wall_dancer"):
		f.append("wall dancer must need a direct kill (shot/kick), not an environment death")
	if _ids(SkillshotScorer.new(set).score(_info(["slide", "slide_kick"], {"source": "slide_kick"}), 0.0)).has("low_rider"):
		f.append("slide kick pays slide tackle, not low rider")
	# stacking: one kill, several awards
	var st := SkillshotScorer.new(set)
	var stack := _ids(st.score(_info(["headshot", "target_airborne", "lash", "wallrun"], {"player_shot": true, "last_bullet": true}), 0.0))
	for want in ["dome_shot", "skeet", "reel_and_deal", "wall_dancer", "final_word"]:
		if not stack.has(want):
			f.append("stacked kill missing %s (got %s)" % [want, stack])
	# double kill within 1.5 s; blast chain
	var dk := SkillshotScorer.new(set)
	dk.score(_info([], {"player_shot": true}), 10.0)
	if not _ids(dk.score(_info([], {"player_shot": true}), 11.0)).has("two_fer"):
		f.append("second kill within 1.5 s must give two_fer")
	if _ids(dk.score(_info([], {"player_shot": true}), 13.0)).has("two_fer"):
		f.append("kill 2 s after the last must not give two_fer")
	var tk := SkillshotScorer.new(set)
	tk.score(_info([], {"player_shot": true}), 20.0)
	if _ids(tk.score(_info([], {"player_shot": true}), 21.0)).has("hat_trick"):
		f.append("two kills are no hat trick")
	if not _ids(tk.score(_info([], {"player_shot": true}), 22.2)).has("hat_trick"):
		f.append("third kill within 2.5 s must give hat_trick")
	if _ids(SkillshotScorer.new(set).score(_info(["headshot"], {"player_shot": true, "distance": 1.0}), 0.0)).has("point_blank"):
		f.append("a point blank headshot pays dome shot, not point blank")
	if _ids(SkillshotScorer.new(set).score(_info([], {"source": "kick", "distance": 1.0}), 0.0)).has("point_blank"):
		f.append("point blank needs a shot")
	var ctx := SkillshotScorer.with_context({"tags": ["kick"]}, null, 0.2)
	if not ctx["tags"].has("low_health") or SkillshotScorer.with_context({"tags": []}, null, 0.9)["tags"].has("low_health"):
		f.append("evaluator low_health context wrong")
	if not SkillshotScorer.charges_overdrive({"combo": SkillshotScorer.MAX_CHAIN}) or SkillshotScorer.charges_overdrive({"combo": 2}) or SkillshotScorer.charges_overdrive({}):
		f.append("only a maxed chain charges the adrenaline kick")
	var bl := SkillshotScorer.new(set)
	if _ids(bl.score(_info(["environment:explosion"]), 5.0)).has("chain_reaction"):
		f.append("first blast kill is no chain")
	if not _ids(bl.score(_info(["environment:explosion"]), 5.1)).has("chain_reaction"):
		f.append("second blast kill within 0.6 s must be a chain reaction")
	# anti-farm: same award repeated inside 20 s pays less, never 0, recovers after the window
	var af := SkillshotScorer.new(set)
	var pts: Array[int] = []
	for i in 8:
		var r := af.score(_info(["headshot"], {"player_shot": true}), i * 2.0)
		for a in r:
			if a["id"] == &"dome_shot":
				pts.append(int(a["points"]))
	for i in range(1, pts.size()):
		if pts[i] > pts[i - 1]:
			f.append("repeat points must not rise: %s" % [pts])
	if pts[0] != 30 or pts[1] >= pts[0] or pts[pts.size() - 1] < 1:
		f.append("anti-farm curve wrong: %s" % [pts])
	var fresh := af.score(_info(["headshot"], {"player_shot": true}), 200.0)
	if int(fresh[0]["points"]) != 30:
		f.append("award did not recover after the window (%d)" % int(fresh[0]["points"]))
	# creative variety is untouched by farming one award
	var var_sc := SkillshotScorer.new(set)
	for i in 6:
		var_sc.score(_info(["headshot"], {"player_shot": true}), i * 3.0)
	var other := var_sc.score(_info(["kick", "environment:spikes"]), 20.0)
	if other.is_empty() or int(other[0]["points"]) != 100:
		f.append("a different award must pay full points even while another is farmed")
	# ammo reward: balanced share of a magazine, fractions carried, capped at reserve max
	var a := WeaponState.new(rev, 0)
	var b := WeaponState.new(pump, 0)
	var states: Array[WeaponState] = [a, b]
	var carry: Array[float] = [0.0, 0.0]
	var got := AmmoReward.give(states, carry, 100.0)
	if a.reserve != 3 or b.reserve != 2 or got != 5:
		f.append("100 points should give 3 revolver + 2 pump rounds, got %d/%d (%d)" % [a.reserve, b.reserve, got])
	AmmoReward.give(states, carry, 10.0)   # 0.3 + 0.2 magazines fractions, nothing whole yet
	if a.reserve != 3 or b.reserve != 2:
		f.append("fractions below one round must wait in the carry")
	for i in 40:
		AmmoReward.give(states, carry, 500.0)
	if a.reserve != rev.reserve_max or b.reserve != pump.reserve_max:
		f.append("reward must cap at reserve_max (%d/%d)" % [a.reserve, b.reserve])
	if AmmoReward.give(states, carry, 500.0) != 0:
		f.append("a full reserve gains nothing")
	# pump numbers: 10 pellets (WPN-1 rebalance)
	if pump.pellets != 10 or pump.display_name != "Bulwark 12":
		f.append("pump must be a 10 pellet shotgun named Bulwark 12")
	var hp := 100.0
	if pump.damage_for_zone(WeaponDef.Zone.HEAD) * 4.0 < hp or pump.damage_for_zone(WeaponDef.Zone.HEAD) * 3.0 >= hp:
		f.append("100 HP unarmoured headshot must need exactly four close-range pellets")
	return f
