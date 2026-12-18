class_name AmmoReward
extends RefCounted
## Skillshot points -> ammo. Every weapon gets the same share of a magazine (so a 4-shell pump and a 6-shot revolver are
## topped up evenly); fractions are carried per weapon so small awards are never lost; reserve is capped by add_reserve.

const POINTS_PER_MAG := 200.0   ## this many points = one full magazine for each weapon

## Returns the rounds actually added across all weapons. `carry` has one float per state.
static func give(states: Array[WeaponState], carry: Array[float], points: float) -> int:
	var added := 0
	for i in states.size():
		var s := states[i]
		carry[i] += points / POINTS_PER_MAG * float(s.mag_cap())
		var n := int(floorf(carry[i]))
		if n > 0:
			carry[i] -= float(n)
			var before := s.reserve
			s.add_reserve(n)
			added += s.reserve - before
	return added
