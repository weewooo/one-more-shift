extends RefCounted

const DMR := preload("res://game/data/weapons/dmr.tres")
const LMG := preload("res://game/data/weapons/lmg.tres")
const RIFLE := preload("res://game/data/weapons/ar.tres")
const SNIPER := preload("res://game/data/weapons/sniper.tres")
const Catalog := preload("res://game/weapons/attachment_catalog.gd")

func run() -> Array:
	var failures := []
	var old := Loadout.snapshot(true)
	for gun in [DMR, LMG]:
		old.parts.erase(gun.id)
		old.optics.erase(gun.id)
	if not Loadout._valid_profile(old) or old.optics.get(&"dmr") != &"scope" or old.optics.get(&"lmg") != &"iron":
		failures.append("six-weapon profile migration")
	if not Loadout.is_valid_pair(DMR.id, LMG.id) or &"scope" in Loadout.optics_for(LMG.id):
		failures.append("loadout or sight compatibility")
	if DMR.auto or not DMR.is_scoped() or DMR.ads_fov() <= SNIPER.ads_fov() or DMR.ads_fov() >= DMR.ads_fov_scale:
		failures.append("marksman rifle must be semi-auto with intermediate zoom")
	if DMR.damage_at(WeaponDef.Zone.BODY, 60) >= 100 or DMR.damage_at(WeaponDef.Zone.HEAD, 60) < 100:
		failures.append("DMR should reward a precise hit at distance")
	if DMR.spread_for(true, 0.0, DMR.spread_bloom - DMR.fire_interval * DMR.bloom_recovery) <= DMR.spread_for(true, 0.0, 0.0):
		failures.append("DMR accuracy does not reward paced shots")
	if not LMG.auto or LMG.mag_size < 2 * RIFLE.mag_size or LMG.reload_time <= RIFLE.reload_time:
		failures.append("heavy automatic capacity or reload tradeoff")
	var spread := LMG.spread_for(true, 0.0, 1.0, 1)
	if LMG.spread_for(true, 0.0, 1.0, 9) >= spread or LMG.spread_for(true, 2.0, 1.0, 9) <= spread:
		failures.append("heavy automatic should settle only when aiming in place")
	if LMG.spread_for(false, 0.0, 1.0, 9) != LMG.spread_for(false, 0.0, 1.0, 1):
		failures.append("sustained fire bonus applied from the hip")
	for gun in [DMR, LMG]:
		var fitted := Catalog.apply(gun, ["brake", "rail"])
		if fitted.reload_time >= gun.reload_time or fitted.recoil_pitch >= gun.recoil_pitch or fitted.optic != gun.optic:
			failures.append("fittings did not change handling or replaced optic")
		if gun.sound != gun.id or WeaponState.reload_sound(gun.sound, &"mag_in") != StringName("%s_mag_in" % gun.id):
			failures.append("weapon audio prefix")
		var state := WeaponState.new(fitted)
		for i in gun.mag_size:
			if not state.try_fire() or state.try_fire():
				failures.append("invalid fire interval")
				break
			state.tick(gun.fire_interval)
		if state.mag != 0 or state.try_fire() or not state.start_reload():
			failures.append("empty magazine or reload")
		if not state.tick(fitted.reload_time + fitted.reload_empty_extra + 0.01) or state.mag != gun.mag_size or state.reserve != gun.reserve_max - gun.mag_size:
			failures.append("reload conservation")
	return failures
