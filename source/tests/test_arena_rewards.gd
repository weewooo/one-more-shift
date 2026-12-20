extends RefCounted

func run() -> Array:
	var f: Array = []
	var m := RunModifiers.new()
	var base := MovementTuning.new()
	var loader := UpgradePool.get_option(&"slide_reload")
	var initial := UpgradePool.weight(loader, m)
	UpgradePool.apply(&"sling", m)
	if not UpgradePool.apply(&"sling", m).has("blocked"):
		f.append("advanced rank prerequisite")
	UpgradePool.apply(&"drift", m)
	UpgradePool.apply(&"sling", m)
	var motion := m.movement(base)
	if motion.slide_steer_rate <= base.slide_steer_rate or motion.grapple_cap_grace <= base.grapple_cap_grace:
		f.append("movement bonuses or shared tuning mutated")
	if UpgradePool.weight(loader, m) <= initial:
		f.append("synergy weight")
	UpgradePool.apply(&"slide_reload", m)
	UpgradePool.apply(&"reload", m)
	m.update_reload(true)
	m.update_reload(true)
	if not is_equal_approx(m.reload_speed_mult, 2.4):
		f.append("slide reload compounded")
	m.update_reload(false)
	if not is_equal_approx(m.reload_speed_mult, 1.2):
		f.append("slide reload did not reset")
	UpgradePool.apply(&"salvage", m)
	for i in 12:
		m.trap_reward()
	if m.super_kick_charges != 2:
		f.append("trap charge cap")
	UpgradePool.apply(&"regen_on", m)
	if not UpgradePool.apply(&"glass_cannon", m).has("blocked") or not UpgradePool.apply(&"regen_on", m).has("blocked"):
		f.append("exclusion or cap")
	var early := ArenaRun.kit_chance(0.7, 1, 1, 1.0, 0.4, 0, false)
	var late := ArenaRun.kit_chance(0.2, 8, 5, 1.0, 0.4, 0, false)
	if early <= 0.0 or late <= early or late > ArenaRun.TUNE.chance_limit:
		f.append("adaptive chance")
	if ArenaRun.kit_chance(0.1, 8, 5, 1.0, 0.4, 99, false) != 1.0:
		f.append("starvation guard")
	if ArenaRun.kit_chance(0.1, 8, 5, 1.0, 0.4, 99, true) or ArenaRun.kit_chance(1.0, 8, 5, 1.0, 0.4, 99, false):
		f.append("blocked or full health")
	return f
