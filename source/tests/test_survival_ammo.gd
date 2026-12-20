extends RefCounted

func run() -> Array:
	var failures := []
	for id in ["revolver", "lmg", "dmr", "pump"]:
		var state := WeaponState.new(load("res://game/data/weapons/%s.tres" % id))
		var states: Array[WeaponState] = [state]
		var stocked := AmmoDrop.survival_chance(states, false)
		state.reserve = 0
		state.mag = 0
		var empty := AmmoDrop.survival_chance(states, false)
		if not (stocked > 0 and stocked < 0.10 and empty > stocked and empty < 1.0):
			failures.append("Survival scarcity %s" % id)
		if AmmoDrop.survival_chance(states, true) >= empty:
			failures.append("Nearby ammo ignored %s" % id)
		var backup := WeaponState.new(state.def, 0)
		states.append(backup)
		if ArenaRun.Wave.rescue(states, 0) != 0:
			failures.append("nonempty backup suppressed emergency reserve")
		backup.mag = 0
		var rounds := ArenaRun.Wave.rescue(states, 0)
		if rounds < 2 or rounds > 8 or state.reserve != rounds or ArenaRun.Wave.rescue(states, 0) != 0:
			failures.append("bounded last reserve for %s" % id)
	return failures
