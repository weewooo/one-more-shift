extends RefCounted
## Pure numbers and texts of the zombie match.
const Rules := preload("res://game/modes/survival_rules.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const Data := preload("res://game/world/zmap/zmap_data.gd")
const Hud := preload("res://game/ui/survival_hud.gd")
const Radar := preload("res://game/ui/survival_radar.gd")

func run() -> Array:
	var f := []
	for w in range(1, 40):
		if Rules.boss(w) != (w % 10 == 0):
			f.append("boss schedule %d" % w)
		if Rules.health(w + 1) < Rules.health(w) or Rules.health(w) > 300.0:
			f.append("health must grow slowly and stop, round %d" % w)
		if Rules.gap(w + 1) > Rules.gap(w) or Rules.alive_limit(w + 1) < Rules.alive_limit(w) or Rules.alive_limit(w, 2) != Rules.alive_limit(w) + Rules.TUNE.coop_alive:
			f.append("pacing %d" % w)
		if absf(Rules.pace_shares(w).reduce(func(a: float, b: float) -> float: return a + b) - 1.0) > 0.001:
			f.append("speed shares %d" % w)
		if Rules.quota(w, 2) < Rules.quota(w, 1) or Rules.quota(w) > Rules.TUNE.round_limit:
			f.append("quota %d" % w)
		for kind in Rules.Kind.size():
			var cfg := Rules.config(w, kind)
			if cfg.weapon != &"claws" or cfg.fire_range > 0.0 or cfg.drop_weapon or cfg.melee_range <= 0.0:
				f.append("armed zombie")
	# docs/MODES.md, section Zombie
	for row: Array in [[1, 60, 6, 6, 2.0], [5, 116, 20, 10, 1.3], [10, 186, 35, 15, 0.75], [15, 216, 50, 20, 0.45], [20, 246, 65, 24, 0.35], [30, 286, 95, 24, 0.35], [45, 300, 96, 24, 0.35]]:
		if roundi(Rules.health(row[0])) != row[1] or Rules.quota(row[0]) != row[2] or Rules.alive_limit(row[0]) != mini(row[3], Rules.TUNE.alive_cap) or not is_equal_approx(Rules.gap(row[0]), row[4]):
			f.append("round table %s: %s %s %s %s" % [row, Rules.health(row[0]), Rules.quota(row[0]), Rules.alive_limit(row[0]), Rules.gap(row[0])])
	for row: Array in [[1, [80, 20, 0, 0]], [10, [25, 35, 30, 10]], [20, [10, 25, 35, 30]], [30, [5, 15, 40, 40]]]:
		var seen := [0, 0, 0, 0]
		for i in 400:
			seen[Rules.pace(row[0], i)] += 1
		for p in 4:
			if absf(seen[p] / 4.0 - row[1][p]) > 3.0:
				f.append("speed classes round %d: %s" % [row[0], seen])
				break
	if Rules.kind(10, 2) != Rules.Kind.TYRANT or Rules.kind(9, 2) == Rules.Kind.TYRANT:
		f.append("the Tyrant comes every tenth round")
	# No sponges: with a first refit no gun needs more than four body hits up to round 15.
	for id: StringName in Rules.GUN_COST:
		var gun := Kiln.upgrade(Kiln.stock(id))
		if ceilf(Rules.health(15) / (gun.damage * gun.pellets)) > 4.0:
			f.append("%s with a first refit needs %d body hits in round 15" % [id, ceili(Rules.health(15) / (gun.damage * gun.pellets))])
	# The starting pistol needs two or three body hits in round 1.
	if Rules.health(1) > 26.0 * 3.0 or Rules.health(1) <= 26.0:
		f.append("opening health")
	if not (Rules.kill_value(&"melee", 0) >= Rules.kill_value(&"head", 0) and Rules.kill_value(&"head", 0) > Rules.kill_value(&"body", 0) and Rules.kill_value(&"body", 0) > Rules.TUNE.hit_points):
		f.append("points order")
	if Rules.how_killed({"tags": ["headshot"]}) != &"head" or Rules.how_killed({"tags": ["kick"]}) != &"melee" or Rules.how_killed({"source": "hazard", "tags": ["kick"]}) != &"env":
		f.append("kill classification")
	var spike := {"source": "hazard", "tags": ["lash"]}
	if Rules.kill_value(&"env", 0) >= Rules.kill_value(&"body", 0):
		f.append("hazard kills must pay less than weapon kills")
	if Rules.damage_limit(spike, Rules.Kind.TYRANT, 3000.0) > 300.0 or not is_finite(Rules.damage_limit(spike, 0, 3000.0)) or is_finite(Rules.damage_limit({"player_shot": true, "tags": []}, 2, 3000.0)):
		f.append("no instant kills on the Tyrant, weapons stay unlimited")
	# Every slot of the real map holds another gun, and each of them has a price.
	var hung := {}
	var used := {}
	for slot: Array in Data.WALLBUYS:
		var id := Rules.wall_gun(slot[4], int(used.get(slot[4], 0)))
		used[slot[4]] = int(used.get(slot[4], 0)) + 1
		if id == Rules.GRENADE:
			continue
		if hung.has(id) or not Rules.GUN_COST.has(id):
			f.append("wall gun twice or without price: %s" % id)
		hung[id] = true
	if hung.size() < 10:
		f.append("only %d different wall guns" % hung.size())
	# Every gun the mode hands out has a reserve of its own, never less than elsewhere. Guns travel by name between both PCs, no table to keep in step.
	for id: StringName in [&"pistol"] + Rules.GUN_COST.keys() + Rules.BOX_POOL.keys():
		if int(Rules.TUNE.reserves.get(id, 0)) <= (load(Loadout.def_path(id)) as WeaponDef).reserve_max or Kiln.stock(id).reserve_max != Rules.TUNE.reserves[id]:
			f.append("%s: reserve %s" % [id, Rules.TUNE.reserves.get(id)])
	for id: StringName in Loadout.FIELD + [&"tacker"]:
		if not hung.has(id) and not Rules.BOX_POOL.has(id):
			f.append("nobody hands out %s" % id)
	if Rules.combat().hook or not CombatRules.new().hook:
		f.append("the hook is off in Zombie and nowhere else")
	if roundi(Rules.grenade_damage(0.0)) != 150 or roundi(Rules.grenade_damage(5.0)) != 40 or Rules.grenade_damage(5.1) > 0.0:
		f.append("grenade damage")
	if Rules.PERKS.size() < 5 or Rules.TUNE.perk_limit != 4 or Rules.perk_index(&"wind") < 0 or Rules.perk_index(&"nope") != -1:
		f.append("perk table")
	var line := Hud.prompt_parts({"action": "BUY", "name": "SMG", "cost": 750, "hold": 0.6}, 700)
	if not line.note.contains("50 SHORT") or line.target != "BUY  SMG" or line.hold != 0.6:
		f.append("prompt must show price and shortfall: %s" % line)
	if not str(line.key).begins_with("Hold ["):
		f.append("a purchase does not say that the key is held: %s" % line.key)
	line = Hud.prompt_parts({"name": "QUICKLOAD", "note": "NO POWER", "idle": true}, 9000)
	if line.key != "" or line.note != "NO POWER":
		f.append("idle station must not invite a hold")
	var centre := Radar.project(Vector3(3, 0, 4), Vector3(3, 0, 4), 1.2, 200.0)
	var ahead := Radar.project(Vector3(0, 0, -10), Vector3.ZERO, 0.0, 200.0)
	var turned := Radar.project(Vector3(-10, 0, 0), Vector3.ZERO, PI * 0.5, 200.0)
	if centre != Vector2(100, 100) or ahead.y >= 100.0 or absf(ahead.x - 100.0) > 0.01 or turned.y >= 99.0 or absf(turned.x - 100.0) > 0.01:
		f.append("minimap must turn with the view: %s %s" % [ahead, turned])
	return f
