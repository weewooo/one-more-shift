extends RefCounted

class Flight extends Node3D:
	var launch_tags: Array = []

	func launch(_velocity: Vector3, info: Dictionary) -> void:
		launch_tags = Launch.merge_tags(launch_tags, info.tags)

	func is_launched() -> bool:
		return not launch_tags.is_empty()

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
		["free_fall", ["kick", "airborne", "environment:fan"], "AIR > KICK > FAN"],
		["sky_hook", ["kick", "airborne", "environment:hook"], "AIR > KICK > HOOK", 275],
		["sky_hook", ["lash", "airborne", "environment:hook"], "AIR > LASH > HOOK", 275],
		["spike_relay", ["kick", "dummy_collision", "environment:spikes"], "KICK > ENEMY HIT > SPIKES", 450],
		["spike_relay", ["slide_kick", "dummy_collision", "environment:spikes"], "SLIDE KICK > ENEMY HIT > SPIKES", 450],
		["conductor", ["lash", "prop_impact", "environment:live_wire"], "LASH > PROP > LIVE WIRE", 285],
		["blast_off", ["player_grenade", "environment:explosion", "environment:void"], "GRENADE > EXPLOSION > VOID", 300],
		["deadline", ["lash", "slide_kick", "press_timed", "environment:press"], "LASH > SLIDE KICK > TIMED PRESS", 310],
		["pin_finish", ["kick", "lash", "pull_kick", "environment:spikes"], "LASH > KICK > SPIKES", 340],
		["switchback", ["lash", "kick", "pull_kick", "lash", "environment:spikes"], "LASH > KICK > LASH > SPIKES", 490],
		["corkboard", ["kick", "lash", "environment:spikes"], "KICK > LASH > SPIKES", 90],
		["loose_cargo", ["environment:press", "cargo_drop", "plate_shot"], "SHOOT LATCH > CARGO DROP", 165],
		["freight_collect", ["kick", "environment:press", "cargo_drop", "plate_shot"], "KICK > SHOOT LATCH > CARGO DROP", 315],
		["rush_order", ["lash", "kick", "environment:press", "cargo_drop", "plate_shot"], "LASH > KICK > SHOOT LATCH > CARGO DROP", 435],
		["air_freight", ["kick", "environment:press", "cargo_drop", "plate_shot", "plate_first"], "SHOOT LATCH > KICK > CARGO DROP", 475],
		["hot_current", ["valve_shot", "steam_jet", "environment:electric"], "SHOOT VALVE > STEAM JET > ELECTRIC", 335],
		["steam_hammer", ["valve_shot", "steam_jet", "environment:wall"], "SHOOT VALVE > STEAM JET > IMPACT", 215],
		["pressure_drop", ["lash", "valve_shot", "steam_jet", "environment:wall"], "LASH > SHOOT VALVE > STEAM JET > IMPACT", 385],
		["double_boiler", ["kick", "valve_shot", "steam_jet", "environment:electric"], "KICK > SHOOT VALVE > STEAM JET > ELECTRIC", 465],
		["steam_return", ["valve_shot", "steam_jet", "kick", "environment:electric"], "SHOOT VALVE > STEAM JET > KICK > ELECTRIC", 455],
		["human_cannon", ["kick", "dummy_collision", "environment:fan"], "KICK > ENEMY HIT > FAN"],
		["return_ticket", ["lash", "kick", "environment:void"], "LASH > KICK > VOID"],
	]:
		scorer.reset()
		var hit := {"source": "hazard", "hazard_id": 23, "tags": row[1]}
		var result := scorer.score(hit, 0.0)
		if result.size() != 1 or result[0].id != row[0] or SkillshotScorer.cause(result[0]) != row[2]:
			f.append("chain %s got %s" % [row, result])
			continue
		if row.size() > 3 and result[0].points != row[3]:
			f.append("wrong single payout %s" % [result])
		var repeat := scorer.score(hit, 2.0)
		if repeat.size() != 1 or repeat[0].points >= result[0].points or scorer.highlight(clock, repeat[0], 10.0):
			f.append("repeat exploit %s" % row[0])
	scorer.reset()
	scorer.score({"source": "hazard", "tags": ["player_grenade", "environment:explosion", "environment:void"]}, 0.0)
	var next := scorer.score({"source": "explosion", "tags": ["environment:explosion"]}, 0.1)
	if next.any(func(a: Dictionary) -> bool: return a.id == &"chain_reaction"):
		f.append("Grenade-assisted falls must not also count as explosive kills")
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
	_flight(f)
	_timing(f)
	return f

func _flight(f: Array) -> void:
	var body := Flight.new()
	Launch.launch(body, Vector3.RIGHT, {"source": "lash", "tags": ["lash"]})
	Launch.launch(body, Vector3.LEFT, {"source": "kick", "tags": ["kick", "lash", "pull_kick"]})
	if body.launch_tags.count("lash") != 1:
		f.append("Kick context faked another pull")
	Launch.launch(body, Vector3.RIGHT, {"source": "lash", "tags": ["lash"]})
	var carried := Launch.merge_tags([], body.launch_tags)
	var combined := Launch.merge_tags(carried, body.launch_tags)
	if combined != ["lash", "kick", "pull_kick", "lash"] or combined != carried:
		f.append("Repeated launch lost or duplicated during attribution")
	combined.append("environment:fan")
	var scored := SkillshotScorer.new().score({"source": "hazard", "tags": combined}, 0.0)
	if scored.size() != 1 or scored[0].id != &"switchback" or SkillshotScorer.cause(scored[0]) != "LASH > KICK > LASH > FAN":
		f.append("Second pull must produce one ordered trap finish")
	body.free()

func _timing(f: Array) -> void:
	var custom := (load(SkillshotScorer.SET_PATH) as SkillshotSet).duplicate() as SkillshotSet
	custom.double_kill_window = 0.25
	custom.triple_kill_window = 0.75
	custom.style_window = 0.5
	var scorer := SkillshotScorer.new(custom)
	var shot := {"player_shot": true, "tags": ["headshot"]}
	var reward := scorer.score(shot, 0.0)
	if reward.is_empty() or reward.back().get("window") != 0.5 or scorer.chain_state(0.51) != Vector2.ZERO:
		f.append("HUD and style deadline must follow the configured window")
	if not scorer.kill_tags(shot, 0.25).has("double_kill") or scorer.kill_tags(shot, 0.26).has("double_kill"):
		f.append("Double kill boundary ignored")
	scorer.score(shot, 0.3)
	var tags := scorer.kill_tags(shot, 0.75)
	if not tags.has("triple_kill") or tags.has("double_kill") or scorer.kill_tags(shot, 0.76).has("triple_kill"):
		f.append("Triple kill window must work independently of the shorter double window")
