extends RefCounted

const GUN := preload("res://game/data/weapons/carbine.tres")
const Catalog := preload("res://game/weapons/attachment_catalog.gd")

func run() -> Array:
	var f := []
	if not Loadout.is_valid_pair(&"carbine", &"ar") or not &"red_dot" in Loadout.optics_for(GUN.id):
		f.append("C3 loadout or optics missing")
	var legacy := Loadout.snapshot(true)
	legacy.optics.erase(&"carbine")
	legacy.parts.erase(&"carbine")
	if not Loadout._valid_profile(legacy) or legacy.optics.get(&"carbine") != &"iron" or legacy.parts.get(&"carbine") != []:
		f.append("legacy profiles must retain all original weapons and add stock C3 fittings")
	var fitted := Catalog.apply(GUN, ["brake", "rail"])
	if fitted.burst_size != 3 or fitted.auto or fitted.reload_time >= GUN.reload_time:
		f.append("fittings changed burst mode or failed to apply")
	for available in [1, 2, 3, 24]:
		var s := WeaponState.new(fitted)
		s.mag = available
		var shots := mini(available, 3)
		for i in shots:
			if not s.try_fire() or s.burst_left != shots - i - 1 or s.try_fire():
				f.append("burst count or fire interval with %d rounds" % available)
			s.tick(GUN.fire_interval)
		if s.mag != available - shots or s.cooldown <= 0.0:
			f.append("burst recovery or ammo drift")
		s.tick(GUN.burst_recovery)
		if s.can_fire() != (available > shots):
			f.append("action did not reset after burst")
	for operation in ["reload", "roll", "interrupt"]:
		var s := WeaponState.new(GUN)
		s.try_fire()
		match operation:
			"reload": s.start_reload()
			"roll": s.roll_reload()
			"interrupt": s.interrupt_burst()
		if s.burst_left != 0 or s.can_fire():
			f.append("%s left a live burst" % operation)
	for id in Loadout.WEAPONS:
		if id != GUN.id and Loadout.def_for(id).burst_size != 1:
			f.append("burst mode leaked to %s" % id)
	return f
