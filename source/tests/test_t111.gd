extends RefCounted
## Headless logic for T1.11: revolver numbers, aim assist curves, drop ammo, speed ratios.

func run() -> Array:
	var f: Array = []
	var d: WeaponDef = load("res://game/data/weapons/revolver.tres")
	var p2: WeaponDef = load("res://game/data/weapons/pump.tres")
	if d == null or p2 == null:
		return ["weapon defs failed to load"]
	if absf(d.fire_interval - 0.55) > 0.001:
		f.append("revolver interval %.3f" % d.fire_interval)
	if d.recoil_pitch * exp(-d.recoil_recovery * d.fire_interval) > 0.01:
		f.append("recoil does not return before the next shot")
	if d.shake_trauma != 0.0 or d.recoil_yaw != 0.0 or d.spread_hip != 0.0:
		f.append("revolver must have no shake, no yaw drift, no spread")
	if d.id != &"revolver" or p2.id != &"pump" or p2.display_name != "Pump Shotgun" or p2.pellets < 2:
		f.append("weapon ids/names wrong")
	# aim assist curves: gentle, bounded, off outside the cones
	if AimAssist.friction_scale(0.0, 0.35) < 0.6 or AimAssist.friction_scale(0.0, 0.35) >= 1.0:
		f.append("friction at default strength should be mild, got %.2f" % AimAssist.friction_scale(0.0, 0.35))
	if AimAssist.friction_scale(AimAssist.FRICTION_CONE_DEG, 1.0) != 1.0 or AimAssist.friction_scale(0.0, 1.0) < AimAssist.MIN_SENS:
		f.append("friction bounds")
	if AimAssist.pull_rate_deg(AimAssist.MAGNET_CONE_DEG, 1.0) != 0.0 or AimAssist.pull_rate_deg(0.0, 1.0) > 6.0 or AimAssist.pull_rate_deg(1.0, 0.0) != 0.0:
		f.append("magnet bounds")
	# drops
	var a := WeaponState.new(d, 0)
	var b := WeaponState.new(p2, 0)
	var st: Array[WeaponState] = [a, b]
	if not AmmoDrop.give(st, AmmoDrop.MAGS_PER_DROP) or a.reserve != d.mag_size or b.reserve != p2.mag_size:
		f.append("drop amounts wrong %d/%d" % [a.reserve, b.reserve])
	# a drop must cover killing a dummy (100 hp): shots needed <= rounds given
	var shots_needed := ceili(100.0 / d.damage)
	if d.mag_size * AmmoDrop.MAGS_PER_DROP < shots_needed:
		f.append("drop smaller than the shots one kill needs")
	# movement: faster, ratios kept
	var t: MovementTuning = load("res://game/data/default_movement.tres")
	if t.sprint_speed < 10.5 or t.walk_speed < 6.8 or t.slide_min_speed >= t.sprint_speed or t.slide_boost_max_speed <= t.sprint_speed \
			or t.soft_cap_speed < t.slide_boost_max_speed or t.air_speed_limit < t.sprint_speed or t.wallrun_min_speed >= t.sprint_speed:
		f.append("movement tuning ratios broken")
	return f
