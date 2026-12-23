extends RefCounted
## Pure numbers and texts of the zombie match.
const Rules := preload("res://game/modes/survival_rules.gd")
const Hud := preload("res://game/ui/survival_hud.gd")
const Radar := preload("res://game/ui/survival_radar.gd")

func run() -> Array:
	var f := []
	for w in range(1, 40):
		if Rules.special(w) != (w % 5 == 0) or Rules.boss(w) != (w % 10 == 0):
			f.append("special schedule %d" % w)
		if Rules.health(w + 1) <= Rules.health(w):
			f.append("health must grow in round %d" % w)
		if Rules.gap(w + 1) > Rules.gap(w) or Rules.alive_limit(w + 1) < Rules.alive_limit(w) or Rules.alive_limit(w, 2) > Rules.TUNE.alive_limit + 2:
			f.append("pacing %d" % w)
		if Rules.quota(w, 2) < Rules.quota(w, 1) or Rules.quota(w) > Rules.TUNE.round_limit:
			f.append("quota %d" % w)
		for kind in 3:
			var cfg := Rules.config(w, kind)
			if cfg.weapon != &"claws" or cfg.fire_range > 0.0 or cfg.drop_weapon or cfg.melee_range <= 0.0:
				f.append("armed zombie")
	var early := 0
	var late := 0
	for i in 30:
		early += int(Rules.kind(3, i) == Rules.Kind.RUNNER)
		late += int(Rules.kind(12, i) == Rules.Kind.RUNNER)
	if early != 0 or late < 15 or Rules.kind(5, 0) != Rules.Kind.RUNNER or Rules.kind(10, 2) != Rules.Kind.TYRANT:
		f.append("walkers first, runners later, swarm on special rounds")
	# The starting pistol needs two or three body hits in round 1.
	if Rules.health(1) > 26.0 * 3.0 or Rules.health(1) <= 26.0:
		f.append("opening health")
	if not (Rules.kill_value(&"melee", 0) >= Rules.kill_value(&"head", 0) and Rules.kill_value(&"head", 0) > Rules.kill_value(&"body", 0) and Rules.kill_value(&"body", 0) > Rules.TUNE.hit_points):
		f.append("points order")
	if Rules.how_killed({"tags": ["headshot"]}) != &"head" or Rules.how_killed({"tags": ["kick"]}) != &"melee" or Rules.how_killed({"source": "hazard", "tags": ["kick"]}) != &"env":
		f.append("kill classification")
	var spike := {"source": "hazard", "tags": ["lash"]}
	if Rules.kill_value(&"env", 0) >= Rules.kill_value(&"body", 0) or Rules.kill_value(&"sling", 0) >= Rules.kill_value(&"body", 0):
		f.append("hazard and sling kills must pay less than weapon kills")
	if Rules.damage_limit(spike, Rules.Kind.TYRANT, 3000.0) > 300.0 or not is_finite(Rules.damage_limit(spike, 0, 3000.0)) or is_finite(Rules.damage_limit({"player_shot": true, "tags": []}, 2, 3000.0)):
		f.append("no instant kills on the Tyrant, weapons stay unlimited")
	for tier in 4:
		for n in 5:
			if not Rules.GUN_COST.has(Rules.wall_gun(tier, n)):
				f.append("wall weapon without price")
	if Rules.PERKS.size() < 5 or Rules.TUNE.perk_limit != 4 or Rules.perk_index(&"wind") < 0 or Rules.perk_index(&"nope") != -1:
		f.append("perk table")
	var line := Hud.prompt_parts({"action": "BUY", "name": "SMG", "cost": 750, "hold": 0.6}, 700)
	if not line.note.contains("50 SHORT") or line.target != "BUY  SMG" or line.hold != 0.6:
		f.append("prompt must show price and shortfall: %s" % line)
	line = Hud.prompt_parts({"name": "QUICKLOAD", "note": "NO POWER", "idle": true}, 9000)
	if line.key != "" or line.note != "NO POWER":
		f.append("idle station must not invite a hold")
	var centre := Radar.project(Vector3(3, 0, 4), Vector3(3, 0, 4), 1.2, 200.0)
	var ahead := Radar.project(Vector3(0, 0, -10), Vector3.ZERO, 0.0, 200.0)
	var turned := Radar.project(Vector3(-10, 0, 0), Vector3.ZERO, PI * 0.5, 200.0)
	if centre != Vector2(100, 100) or ahead.y >= 100.0 or absf(ahead.x - 100.0) > 0.01 or turned.y >= 99.0 or absf(turned.x - 100.0) > 0.01:
		f.append("minimap must turn with the view: %s %s" % [ahead, turned])
	return f
