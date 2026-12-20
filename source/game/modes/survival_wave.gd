extends RefCounted

const META := &"oms_survival"
const ROOM := &"warehouse_hall"
static var TUNE := preload("res://game/data/survival_tuning.gd").new()
const NORMAL := preload("res://game/data/enemies/infected.tres")
const ELITE := preload("res://game/data/enemies/infected_elite.tres")

static func quota(wave: int, density: float) -> int:
	return clampi(roundi((TUNE.opening_quota + (wave - 1) * TUNE.quota_step) * density), 1, TUNE.quota_limit)

static func limit(wave: int) -> int:
	return mini(TUNE.active_limit, TUNE.opening_alive + (wave - 1) / 2)

static func interval(wave: int) -> float:
	return maxf(TUNE.minimum_interval, TUNE.spawn_interval - (wave - 1) * TUNE.acceleration)

static func elite_wave(wave: int) -> bool:
	return wave > 0 and wave % TUNE.elite_interval == 0

static func config(wave: int, elite: bool) -> EnemyConfig:
	var cfg := (ELITE if elite else NORMAL).duplicate() as EnemyConfig
	var pace := minf(TUNE.speed_limit, 1.0 + TUNE.speed_gain * (wave - 1))
	cfg.walk_speed *= pace
	cfg.run_speed *= pace
	cfg.melee_damage *= minf(TUNE.damage_limit, 1.0 + TUNE.damage_gain * (wave - 1))
	return cfg

static func perk(rng: RandomNumberGenerator, mods: RunModifiers) -> Dictionary:
	# Automatic pickup must never impose a trade-off or bypass ammunition scarcity.
	var pool := UpgradePool.available(mods).filter(func(o: Dictionary) -> bool:
		return o.kind != "tradeoff" and o.id not in [&"ammo_refill", &"heal_now"])
	if pool.is_empty():
		return {}
	var weights := PackedFloat32Array()
	for option: Dictionary in pool:
		weights.append(UpgradePool.weight(option, mods))
	return pool[rng.rand_weighted(weights)]
