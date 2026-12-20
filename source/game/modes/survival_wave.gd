extends RefCounted

const META := &"oms_survival"
const ROOM := &"survival_compound"
static var TUNE := preload("res://game/data/survival_tuning.gd").new()
const RUNNER := preload("res://game/data/enemies/infected_runner.tres")
const NORMAL := preload("res://game/data/enemies/infected.tres")
const ELITE := preload("res://game/data/enemies/infected_elite.tres")

static func quota(wave: int, density: float) -> int:
	if wave <= 1:
		return TUNE.opening_quota
	var early := mini(wave - 1, TUNE.gentle_rounds - 1)
	var base := TUNE.opening_quota + early * TUNE.opening_growth + maxi(0, wave - TUNE.gentle_rounds) * TUNE.quota_step
	return clampi(roundi(base * density), TUNE.opening_quota + 1, TUNE.quota_limit)

static func limit(wave: int) -> int:
	var early := mini(wave - 1, TUNE.gentle_rounds - 1)
	return mini(TUNE.active_limit, TUNE.opening_alive + early + maxi(0, wave - TUNE.gentle_rounds) / 2)

static func interval(wave: int) -> float:
	if wave <= TUNE.gentle_rounds:
		return TUNE.opening_gap - (wave - 1) * TUNE.opening_gap_step
	return maxf(TUNE.minimum_interval, (TUNE.spawn_interval - (wave - TUNE.gentle_rounds) * TUNE.acceleration) * TUNE.interval_factor)

static func elite_wave(wave: int) -> bool:
	return wave > 0 and wave % TUNE.elite_interval == 0

static func pack_size(wave: int) -> int:
	return mini(limit(wave), TUNE.pack_size + (wave - 1) / TUNE.elite_interval)

static func runner(wave: int, index: int) -> bool:
	var every := TUNE.runner_late if wave >= TUNE.elite_interval else TUNE.runner_every
	return wave >= TUNE.runner_start and (index + 1) % every == 0

static func payout(info: Dictionary, elite: bool, assisted: bool) -> Dictionary:
	var tags: Array = info.get("tags", [])
	var head := bool(info.get("player_shot", false)) and tags.has("headshot")
	var special: bool = info.get("source") == "hazard" or tags.has("dummy_collision")
	var indirect: bool = info.get("source") in ["enemy", "hazard", "impact", "explosion"] and not info.get("player_grenade", false)
	var assist: bool = assisted and indirect and not head and not (tags.has("kick") or tags.has("slide_kick") or tags.has("lash"))
	var reward := TUNE.elite_reward if elite else TUNE.normal_reward
	if assist and not elite:
		reward = TUNE.assist_reward
	elif head:
		reward += TUNE.headshot_bonus
	elif special:
		reward += TUNE.environmental_bonus
	return {"value": reward, "head": head, "assist": assist}

static func config(wave: int, elite: bool, fast := false) -> EnemyConfig:
	var cfg := (ELITE if elite else (RUNNER if fast else NORMAL)).duplicate() as EnemyConfig
	var warmup := clampf(float(wave - 1) / TUNE.warmup_rounds, 0.0, 1.0)
	var growth := maxi(0, wave - TUNE.warmup_rounds - 1)
	var pace := minf(TUNE.speed_limit, 1.0 + TUNE.speed_gain * growth)
	if elite:
		cfg.max_health = minf(TUNE.boss_max_health, cfg.max_health + TUNE.boss_health_growth * maxi(0, wave - TUNE.elite_interval))
	else:
		var health := minf(TUNE.max_health, TUNE.early_health + TUNE.health_growth * (wave - 1))
		cfg.max_health = roundf(health * TUNE.fast_health_ratio) if fast else health
		if not fast:
			pace *= lerpf(TUNE.initial_speed / cfg.run_speed, 1.0, warmup)
			cfg.vault_time = lerpf(TUNE.early_vault, cfg.vault_time, warmup)
			cfg.melee_damage = lerpf(TUNE.opening_damage, cfg.melee_damage, warmup)
	cfg.walk_speed *= pace
	cfg.run_speed *= pace
	cfg.melee_damage *= minf(TUNE.damage_limit, 1.0 + TUNE.damage_gain * growth)
	cfg.weapon = &"claws"
	cfg.fire_range = 0.0
	cfg.drop_weapon = false
	return cfg

static func perk(rng: RandomNumberGenerator, mods: RunModifiers, skip := &"") -> Dictionary:
	# Automatic pickup must never impose a trade-off or bypass ammunition scarcity.
	var pool := UpgradePool.available(mods).filter(func(o: Dictionary) -> bool:
		return o.id != skip and o.kind != "tradeoff" and o.id not in [&"ammo_refill", &"heal_now"])
	if pool.is_empty():
		return {}
	var weights := PackedFloat32Array()
	for option: Dictionary in pool:
		weights.append(UpgradePool.weight(option, mods))
	return pool[rng.rand_weighted(weights)]


static func rescue(states: Array[WeaponState], current: int) -> int:
	if current < 0 or current >= states.size():
		return 0
	for weapon in states:
		if weapon.mag > 0 or weapon.reserve > 0:
			return 0
	var gun := states[current]
	gun.add_reserve(clampi(ceili(gun.mag_cap() * TUNE.rescue_fraction), TUNE.minimum_rounds, TUNE.maximum_rounds))
	return gun.reserve
