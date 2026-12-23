extends RefCounted
## Zombie sells ammo at walls. Bodies only leave a case when the player is practically dry.

func run() -> Array:
	var failures := []
	for id in ["revolver", "lmg", "dmr", "pump"]:
		var state := WeaponState.new(load("res://game/data/weapons/%s.tres" % id))
		var states: Array[WeaponState] = [state]
		if AmmoDrop.survival_chance(states, false) != 0.0:
			failures.append("Stocked %s must not find ammo on bodies" % id)
		state.reserve = 0
		state.mag = 0
		var empty := AmmoDrop.survival_chance(states, false)
		if empty <= 0.0 or empty >= 1.0 or AmmoDrop.survival_chance(states, true) != 0.0:
			failures.append("Dry %s needs an occasional case, never two at once" % id)
	return failures
