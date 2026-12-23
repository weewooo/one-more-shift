extends RefCounted
## Pure numbers of the round-based zombie match. No nodes, no state: solo, co-op host and tests share them.
const META := &"oms_survival"
static var TUNE := preload("res://game/data/survival_tuning.gd").new()
const WALKER := preload("res://game/data/enemies/infected.tres")
const RUNNER := preload("res://game/data/enemies/infected_runner.tres")
const TYRANT := preload("res://game/data/enemies/infected_elite.tres")

enum Kind { WALKER, RUNNER, TYRANT }
enum Drop { AMMO, ONE_HIT, DOUBLE, CLEAR, BOARDS }

## Network ids are the array positions. Append only.
const PERKS: Array[Dictionary] = [
	{"id": &"bulwark", "name": "BULWARK", "desc": "DOUBLE HEALTH", "cost": 2500, "color": Color("d8695e"), "paint": &"paint_red"},
	{"id": &"quickload", "name": "QUICKLOAD", "desc": "FASTER RELOAD", "cost": 3000, "color": Color("7fae95"), "paint": &"paint_green"},
	{"id": &"rapid", "name": "RAPID CYCLE", "desc": "HIGHER FIRE RATE", "cost": 2000, "color": Color("dba949"), "paint": &"paint_yellow"},
	{"id": &"wind", "name": "SECOND WIND", "desc": "SELF REVIVE", "cost": 1500, "color": Color("6fa9ba"), "paint": &"paint_blue"},
	{"id": &"longhaul", "name": "LONG HAUL", "desc": "FASTER RUN, STRONGER KICK AND LASH", "cost": 2000, "color": Color("c9b48e"), "paint": &"panel_sand"},
]
const DROPS: Array[Dictionary] = [
	{"id": &"max_ammo", "name": "FULL LOAD", "note": "ALL RESERVES FULL", "kind": "ammo"},
	{"id": &"one_hit", "name": "ONE HIT", "note": "EVERY HIT KILLS", "kind": "kick"},
	{"id": &"double", "name": "DOUBLE SHIFT", "note": "DOUBLE POINTS", "kind": "supply"},
	{"id": &"clear", "name": "CLEAR OUT", "note": "ALL ZOMBIES DOWN", "kind": "lash"},
	{"id": &"boards", "name": "BOARD UP", "note": "ALL WINDOWS REPAIRED", "kind": "survive"},
]
## Wall guns per map tier, handed out in map order. Prices belong to the gun.
const WALL_TIERS := [[&"revolver", &"smg"], [&"pump", &"carbine", &"smg"], [&"ar", &"dmr", &"carbine"], [&"lmg", &"sniper"]]
const GUN_COST := {&"revolver": 500, &"smg": 750, &"pump": 900, &"carbine": 1100, &"ar": 1300, &"dmr": 1300, &"lmg": 1750, &"sniper": 1750, &"pistol": 250}
const BOX_POOL := {&"revolver": 1.0, &"smg": 1.0, &"pump": 1.0, &"carbine": 1.1, &"ar": 1.1, &"dmr": 1.1, &"lmg": 1.1, &"sniper": 1.0, &"kiln_arc": 0.6, &"kiln_scatter": 0.6}

static func perk_index(id: StringName) -> int:
	for i in PERKS.size():
		if PERKS[i].id == id:
			return i
	return -1

static func special(wave: int) -> bool:
	return wave > 0 and wave % TUNE.special_every == 0

static func boss(wave: int) -> bool:
	return wave > 0 and wave % TUNE.boss_every == 0

static func quota(wave: int, players := 1, density := 1.0) -> int:
	var counts: Array[int] = TUNE.round_counts
	var base := float(counts[clampi(wave, 1, counts.size()) - 1]) + maxi(0, wave - counts.size()) * TUNE.round_growth
	if special(wave):
		base *= TUNE.special_share
	if players > 1:
		base *= TUNE.coop_factor
	return clampi(roundi(base * density), 4, TUNE.round_limit)

static func alive_limit(wave: int, players := 1) -> int:
	return mini(TUNE.alive_limit, floori(TUNE.alive_start + (wave - 1) * TUNE.alive_growth) + (2 if players > 1 else 0))

static func gap(wave: int, players := 1) -> float:
	return maxf(TUNE.gap_limit, TUNE.gap_start * pow(TUNE.gap_factor, wave - 1) / (1.25 if players > 1 else 1.0))

## `index` counts this round's arrivals. The share is spread evenly, so a pack never consists of runners by accident.
static func kind(wave: int, index: int) -> int:
	if boss(wave) and index == 2:
		return Kind.TYRANT
	if special(wave):
		return Kind.RUNNER
	if wave < TUNE.runner_first:
		return Kind.WALKER
	var share := minf(TUNE.runner_share_limit, TUNE.runner_share_step * (wave - TUNE.runner_first + 1))
	return Kind.RUNNER if floori((index + 1) * share) > floori(index * share) else Kind.WALKER

const WOUNDS: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")

static func health(wave: int) -> float:
	var linear := mini(wave, TUNE.health_linear_rounds) - 1
	var value: float = TUNE.walker_health + TUNE.health_per_round * linear
	return roundf(value * pow(TUNE.health_factor, maxi(0, wave - TUNE.health_linear_rounds)))

static func config(wave: int, what: int) -> EnemyConfig:
	var source: EnemyConfig = [WALKER, RUNNER, TYRANT][what]
	var cfg := source.duplicate() as EnemyConfig
	match what:
		Kind.WALKER:
			cfg.max_health = health(wave)
			cfg.run_speed = minf(TUNE.walker_speed_limit, TUNE.walker_speed + TUNE.walker_speed_step * (wave - 1))
			cfg.vault_time = maxf(cfg.vault_time, 1.3 - 0.06 * wave)
		Kind.RUNNER:
			cfg.max_health = roundf(health(wave) * TUNE.fast_health_ratio)
		Kind.TYRANT:
			cfg.max_health = roundf(health(wave) * 12.0)
	# Wound limits grow with health only up to a cap. Past it a late zombie or the Tyrant would die of its wounds long before
	# its health is gone, so the threshold carries on from there.
	cfg.trauma_threshold *= maxf(1.0, cfg.max_health / (WOUNDS.health_reference * WOUNDS.toughness_max))
	cfg.walk_speed = cfg.run_speed * 0.8
	if what != Kind.TYRANT:
		cfg.melee_damage = minf(TUNE.claw_damage_limit, TUNE.claw_damage + TUNE.claw_damage_step * (wave - 1)) * (0.8 if what == Kind.RUNNER else 1.0)
	else:
		cfg.melee_damage = 60.0
	# Later rounds shake off a knockdown faster, so boots and lash buy time but never hold a round.
	cfg.getup_speed *= minf(TUNE.getup_limit, 1.0 + TUNE.getup_step * (wave - 1))
	cfg.weapon = &"claws"
	cfg.fire_range = 0.0
	cfg.drop_weapon = false
	return cfg

## Limits for hook, sling, magnet and hazards in this mode, on top of the shared combat tuning.
static func combat() -> CombatRules:
	var r := CombatRules.new()
	r.magnet_mult = TUNE.magnet
	r.hook_assist_mult = TUNE.hook_assist
	r.sling_hold_time = TUNE.sling_hold
	r.sling_cooldown = TUNE.sling_pause
	r.sling_speed_mult = TUNE.sling_speed
	r.strong_health = TUNE.strong_health
	r.strong_can_hang = false
	r.strong_magnet = false
	r.strong_hazard_damage = TUNE.tyrant_share
	r.trap_points = TUNE.skill_share
	return r

## `how`: body, head, melee, sling, env, trap, clear
static func kill_value(how: StringName, what: int) -> int:
	if how == &"clear":
		return 0
	if what == Kind.TYRANT:
		return TUNE.boss_points
	match how:
		&"head": return TUNE.head_points
		&"melee": return TUNE.melee_points
		&"sling": return TUNE.sling_points
		&"env": return TUNE.environment_points
		&"trap": return TUNE.trap_points
	return TUNE.kill_points

static func how_killed(info: Dictionary) -> StringName:
	var tags: Array = info.get("tags", [])
	if tags.has("headshot"):
		return &"head"
	if info.get("source") == "hazard" or tags.has("dummy_collision") or info.has("hazard_id"):
		return &"env"
	if info.get("player_shot", false):
		return &"body"
	if tags.has("lash") or tags.has("sling"):
		return &"sling"
	return &"melee" if tags.has("kick") or tags.has("slide_kick") else &"body"

## Most damage a non-weapon hit may take from a zombie. INF = no limit.
static func damage_limit(info: Dictionary, what: int, max_health: float) -> float:
	var how := how_killed(info)
	if info.get("zombie_how", &"") != &"" or info.get("player_shot", false):
		return INF
	if what == Kind.TYRANT:
		return max_health * TUNE.tyrant_share if how != &"body" or info.get("source") in ["impact", "explosion", "hazard"] else INF
	if how == &"env":
		return TUNE.hazard_damage
	return TUNE.sling_damage if how == &"sling" or info.get("source") == "impact" else INF

static func ammo_cost(id: StringName, tier: int) -> int:
	return TUNE.tier_ammo_cost if tier > 0 else roundi(float(GUN_COST.get(id, 1000)) * TUNE.ammo_share)

static func wall_gun(tier: int, nth: int) -> StringName:
	var list: Array = WALL_TIERS[clampi(tier, 0, WALL_TIERS.size() - 1)]
	return list[nth % list.size()]
