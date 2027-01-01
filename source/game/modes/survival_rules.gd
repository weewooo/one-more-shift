extends RefCounted
## Pure numbers of the round-based zombie match. No nodes, no state: solo, co-op host and tests share them.
const META := &"oms_survival"
static var TUNE := preload("res://game/data/survival_tuning.gd").new()
const WALKER := preload("res://game/data/enemies/infected.tres")
const RUNNER := preload("res://game/data/enemies/infected_runner.tres")
const TYRANT := preload("res://game/data/enemies/infected_elite.tres")

enum Kind { WALKER, RUNNER, TYRANT, CRAWLER, BLOATER, SCREAMER }   ## on the wire, append only
enum Pace { SHAMBLE, WALK, JOG, SPRINT }
enum Drop { AMMO, ONE_HIT, DOUBLE, CLEAR, BOARDS }

## Network ids are the array positions. Append only.
const PERKS: Array[Dictionary] = [
	{"id": &"bulwark", "name": "BULWARK", "desc": "DOUBLE HEALTH", "cost": 3000, "color": Color("d8695e"), "paint": &"paint_red"},
	{"id": &"quickload", "name": "QUICKLOAD", "desc": "FASTER RELOAD", "cost": 3500, "color": Color("7fae95"), "paint": &"paint_green"},
	{"id": &"rapid", "name": "RAPID CYCLE", "desc": "HIGHER FIRE RATE", "cost": 2500, "color": Color("dba949"), "paint": &"paint_yellow"},
	{"id": &"wind", "name": "SECOND WIND", "desc": "SELF REVIVE", "cost": 2000, "color": Color("6fa9ba"), "paint": &"paint_blue"},
	{"id": &"longhaul", "name": "LONG HAUL", "desc": "FASTER RUN, STRONGER AND QUICKER KICK", "cost": 2500, "color": Color("c9b48e"), "paint": &"panel_sand"},
]
const DROPS: Array[Dictionary] = [
	{"id": &"max_ammo", "name": "FULL LOAD", "note": "ALL RESERVES FULL", "kind": "ammo"},
	{"id": &"one_hit", "name": "ONE HIT", "note": "EVERY HIT KILLS", "kind": "kick"},
	{"id": &"double", "name": "DOUBLE SHIFT", "note": "DOUBLE POINTS", "kind": "supply"},
	{"id": &"clear", "name": "CLEAR OUT", "note": "ALL ZOMBIES DOWN", "kind": "lash"},
	{"id": &"boards", "name": "BOARD UP", "note": "ALL WINDOWS REPAIRED", "kind": "survive"},
]
## Wall slots per map tier in map order (zmap_data.gd). No gun hangs twice. The last entry of the middle tiers are grenades.
## Midge and Splitter come from the crate.
const GRENADE := &"grenade"
const WALL_TIERS := [[&"revolver", &"smg"], [&"pump", &"tacker", &"carbine", GRENADE], [&"dmr", &"ar", &"ridgeback", GRENADE], [&"lmg", &"sniper"]]
const GUN_COST := {&"revolver": 500, &"smg": 750, &"pump": 900, &"tacker": 1000, &"carbine": 1100, &"ar": 1300, &"dmr": 1300, &"ridgeback": 1400, &"lmg": 1750, &"sniper": 1750, &"pistol": 250}
const BOX_POOL := {&"revolver": 1.0, &"smg": 1.0, &"pump": 1.0, &"carbine": 1.1, &"ar": 1.1, &"dmr": 1.1, &"lmg": 1.1, &"sniper": 1.0, &"kiln_arc": 0.6, &"kiln_scatter": 0.6,
	&"midge": 1.0, &"splitter": 1.0, &"ridgeback": 1.0, &"tacker": 1.0}

static func perk_index(id: StringName) -> int:
	for i in PERKS.size():
		if PERKS[i].id == id:
			return i
	return -1

static func boss(wave: int) -> bool:
	return wave > 0 and wave % TUNE.boss_every == 0

static func quota(wave: int, players := 1, density := 1.0) -> int:
	var counts: Array[int] = TUNE.round_counts
	var base := float(counts[clampi(wave, 1, counts.size()) - 1]) + maxi(0, wave - counts.size()) * TUNE.round_growth
	if players > 1:
		base *= TUNE.coop_factor
	return clampi(roundi(base * density), 4, TUNE.round_limit)

static func alive_limit(wave: int, players := 1) -> int:
	return mini(TUNE.alive_cap, roundi(curve(TUNE.pace_rounds, TUNE.alive_counts, wave))) + (TUNE.coop_alive if players > 1 else 0)

static func gap(wave: int, players := 1) -> float:
	return curve(TUNE.pace_rounds, TUNE.gap_seconds, wave) / (1.25 if players > 1 else 1.0)

## Straight lines between the entries of a table, flat outside of it.
static func curve(rounds: Array[float], values: Array[float], wave: int) -> float:
	for i in range(1, rounds.size()):
		if wave < rounds[i]:
			return lerpf(values[i - 1], values[i], clampf((wave - rounds[i - 1]) / (rounds[i] - rounds[i - 1]), 0.0, 1.0))
	return values[-1]

## Shares of shamblers, walkers, joggers and sprinters in a round, together 1.
static func pace_shares(wave: int) -> Array[float]:
	var out: Array[float] = []
	for table: Array[float] in [TUNE.share_shamble, TUNE.share_walk, TUNE.share_jog]:
		out.append(curve(TUNE.share_rounds, table, wave) / 100.0)
	out.append(maxf(0.0, 1.0 - out[0] - out[1] - out[2]))
	return out

## `index` counts this round's arrivals. Golden ratio steps spread the shares evenly, so a pack never consists of sprinters
## by accident.
static func pace(wave: int, index: int) -> int:
	var at := fposmod(0.31 * wave + 0.6180339887 * (index + 0.5), 1.0)
	var shares := pace_shares(wave)
	for i in shares.size():
		at -= shares[i]
		if at < 0.0:
			return i
	return Pace.WALK

static func kind(wave: int, index: int) -> int:
	var special: int = specials(wave).get(index, -1)
	if special >= 0:
		return special
	return Kind.RUNNER if pace(wave, index) == Pace.SPRINT else Kind.WALKER

static var _specials := {}
static var _specials_of := -1
## Arrival number -> special type. Crawlers come as one pack, bloaters and screamers one by one, spread over the round. Whoever
## finds his place taken comes right after it.
static func specials(wave: int) -> Dictionary:
	if wave == _specials_of:
		return _specials
	var out := {}
	var total := quota(wave)
	if boss(wave):
		out[2] = Kind.TYRANT
	for j in crawlers(wave):
		out[total * 3 / 10 + j] = Kind.CRAWLER
	for row: Array in [[Kind.BLOATER, bloaters(wave), 0.2], [Kind.SCREAMER, screamers(wave), 0.45]]:
		for j: int in row[1]:
			var at := int(total * (row[2] + 0.5 * j / row[1]))
			while out.has(at):
				at += 1
			out[at] = row[0]
	_specials = out
	_specials_of = wave
	return out

static func crawlers(wave: int) -> int:
	return mini(TUNE.crawler_pack.y, TUNE.crawler_pack.x + (wave - TUNE.crawler_first) / 4) if TUNE.crawler_first > 0 and wave >= TUNE.crawler_first else 0

static func bloaters(wave: int) -> int:
	return mini(TUNE.bloater_most, 1 + (wave - TUNE.bloater_first) / 5) if wave >= TUNE.bloater_first else 0

static func screamers(wave: int) -> int:
	return mini(TUNE.screamer_most, 1 + (wave - TUNE.screamer_first) / 6) if wave >= TUNE.screamer_first else 0

const WOUNDS: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")

static func health(wave: int) -> float:
	var late: float = maxf(0.0, wave - TUNE.health_rounds[-1]) * TUNE.health_per_round
	return minf(TUNE.health_limit, roundf(curve(TUNE.health_rounds, TUNE.health_values, wave) + late))

## Place of one zombie inside its speed range, 0..1. Same draw as InfectedAnim.pace_of, so speed and steps fit together and
## both clients agree.
static func own_tempo(id: int) -> float:
	return float(hash(id * 7919 + 11 * 104729) % 9973) / 9973.0

## `at` 0..1 is the zombie's own place inside the speed range of its class.
static func config(wave: int, what: int, step := Pace.WALK, at := 0.5) -> EnemyConfig:
	var source: EnemyConfig = [WALKER, RUNNER, TYRANT, WALKER, WALKER, WALKER][what]
	var cfg := source.duplicate() as EnemyConfig
	match what:
		Kind.WALKER:
			cfg.max_health = health(wave)
			cfg.run_speed = lerpf(TUNE.pace_speed[step].x, TUNE.pace_speed[step].y, at)
			cfg.vault_time = maxf(cfg.vault_time, 1.3 - 0.06 * wave)
		Kind.RUNNER:
			cfg.max_health = roundf(health(wave) * TUNE.fast_health_ratio)
			cfg.run_speed = lerpf(TUNE.pace_speed[Pace.SPRINT].x, TUNE.pace_speed[Pace.SPRINT].y, at)
		Kind.TYRANT:
			cfg.max_health = roundf(health(wave) * (TUNE.tyrant_health + TUNE.tyrant_health_step * maxi(0, wave - TUNE.boss_every)))
		Kind.CRAWLER:
			cfg.max_health = roundf(health(wave) * TUNE.crawler_health)
			cfg.run_speed = lerpf(TUNE.crawler_speed.x, TUNE.crawler_speed.y, at)
			cfg.crawls = true
		Kind.BLOATER:
			cfg.model_path = TYRANT.model_path
			cfg.max_health = roundf(health(wave) * TUNE.bloater_health)
			cfg.run_speed = lerpf(TUNE.bloater_speed.x, TUNE.bloater_speed.y, at)
			cfg.vault_time = TYRANT.vault_time
			cfg.gait_rate = TYRANT.gait_rate
			cfg.step_sound = TYRANT.step_sound
		Kind.SCREAMER:
			cfg.model_path = TYRANT.model_path
			cfg.max_health = health(wave)
			cfg.run_speed = lerpf(TUNE.screamer_speed.x, TUNE.screamer_speed.y, at)
	# Wound limits grow with health only up to a cap. Past it a late zombie or the Tyrant would die of its wounds long before
	# its health is gone, so the threshold carries on from there.
	cfg.trauma_threshold *= maxf(1.0, cfg.max_health / (WOUNDS.health_reference * WOUNDS.toughness_max))
	cfg.gait_rate *= lerpf(0.9, 1.1, at)
	cfg.head_kills = wave <= TUNE.head_kills_until and what != Kind.TYRANT
	cfg.walk_speed = cfg.run_speed * 0.8
	if what != Kind.TYRANT:
		cfg.melee_damage = minf(TUNE.claw_damage_limit, TUNE.claw_damage + TUNE.claw_damage_step * (wave - 1)) * (0.8 if what == Kind.RUNNER else TUNE.crawler_claw if what == Kind.CRAWLER else 1.0)
	else:
		cfg.melee_damage = 60.0
	# Later rounds shake off a knockdown faster, so boots and lash buy time but never hold a round.
	cfg.getup_speed *= minf(TUNE.getup_limit, 1.0 + TUNE.getup_step * (wave - 1))
	cfg.weapon = &"claws"
	cfg.fire_range = 0.0
	cfg.drop_weapon = false
	return cfg

## No hook here. Limits for magnet, throws and hazards, on top of the shared combat tuning.
static func combat() -> CombatRules:
	var r := CombatRules.new()
	r.magnet_mult = TUNE.magnet
	r.hook = false
	r.strong_health = TUNE.strong_health
	r.strong_can_hang = false
	r.strong_magnet = false
	r.strong_hazard_damage = TUNE.tyrant_share
	return r

## Pause after a finished round.
static func rest(wave: int) -> float:
	return TUNE.boss_rest if boss(wave) else TUNE.long_rest if wave >= 3 else TUNE.round_rest

static func clear_value(wave: int) -> int:
	return TUNE.round_points + TUNE.round_points_step * wave

## Reward of the job of a round (survival_jobs.gd), to every player.
static func job_pay(wave: int) -> int:
	return mini(TUNE.job_pay_most, TUNE.job_pay_first + TUNE.job_pay_step * (wave - TUNE.job_first)) if wave >= TUNE.job_first else 0

## `how`: body, head, melee, grenade, env, trap, bled, clear
static func kill_value(how: StringName, what: int) -> int:
	if how == &"clear":
		return 0
	if what == Kind.TYRANT:
		return TUNE.boss_points
	match how:
		&"head": return TUNE.head_points
		&"melee": return TUNE.melee_points
		&"grenade": return TUNE.grenade_points
		&"bled": return TUNE.kill_points / 2   ## a maimed zombie that bled out
		&"env": return TUNE.environment_points
		&"trap": return TUNE.trap_points
	return TUNE.kill_points

static func how_killed(info: Dictionary) -> StringName:
	var tags: Array = info.get("tags", [])
	if tags.has("headshot"):
		return &"head"
	if info.get("player_grenade", false):
		return &"grenade"
	if info.get("source") == "hazard" or tags.has("dummy_collision") or info.has("hazard_id"):
		return &"env"
	if info.get("player_shot", false):
		return &"body"
	return &"melee" if tags.has("kick") or tags.has("slide_kick") else &"body"

## Most damage a non-weapon hit may take from a zombie. INF = no limit.
static func damage_limit(info: Dictionary, what: int, max_health: float) -> float:
	var how := how_killed(info)
	if info.get("zombie_how", &"") != &"" or info.get("player_shot", false):
		return INF
	if how == &"grenade":
		return INF
	if what == Kind.TYRANT:
		return max_health * TUNE.tyrant_share if how != &"body" or info.get("source") in ["impact", "explosion", "hazard"] else INF
	if how == &"env":
		return TUNE.hazard_damage
	return TUNE.throw_damage if info.get("source") == "impact" else INF

static func kick_pause(owned: Array) -> float:
	return TUNE.kick_pause * (TUNE.kick_haste if owned.has(&"longhaul") else 1.0)

static func grenade_damage(distance: float) -> float:
	return lerpf(TUNE.grenade_damage.y, TUNE.grenade_damage.x, 1.0 - smoothstep(0.75, TUNE.grenade_radius, distance)) if distance <= TUNE.grenade_radius else 0.0

## Numbers of this mode for a thrown grenade, solo and co-op.
static func arm_grenade(shell: Node) -> void:
	shell.radius = TUNE.grenade_radius
	shell.damage = TUNE.grenade_damage.x
	shell.edge = TUNE.grenade_damage.y / TUNE.grenade_damage.x
	shell.push = TUNE.grenade_push

## Whoever survives a grenade up close loses the nearer leg.
static func take_leg(unit: Node3D, at: Vector3) -> void:
	var out := (unit.global_position - at) * Vector3(1, 0, 1)
	var zone := &"leg_l" if (at - unit.global_position).dot(unit.global_basis.x) < 0.0 else &"leg_r"
	unit.trauma.sever(unit, zone, &"blast", out.normalized() if out.length() > 0.05 else Vector3.UP, 0.8)

static func ammo_cost(id: StringName, tier: int) -> int:
	var share := roundi(float(GUN_COST.get(id, 1000)) * TUNE.ammo_share)
	return maxi(TUNE.tier_ammo_cost[tier], share)      # a refitted gun is never cheaper to feed than a plain one

static func wall_gun(tier: int, nth: int) -> StringName:
	var list: Array = WALL_TIERS[clampi(tier, 0, WALL_TIERS.size() - 1)]
	return list[nth % list.size()]
