extends RefCounted
## Push of one bullet or pellet in kg m/s along the shot, from WeaponDef.corpse_push.
static func of(gun: WeaponDef) -> float:
	return gun.corpse_push if gun != null else 14.0

## All pellets of one trigger pull that reached this body.
static func of_hit(info: Dictionary) -> float:
	return of(info.get("weapon") as WeaponDef) * maxi(1, int(info.get("pellet_hits", 1)))

## What a dead body of 62 kg gets per bullet or pellet. A real pistol round would not move it at all, so single bullets are lifted along a
## curve that keeps their order: 26 submachine gun, 40 pistol, 42 rifle, 105 revolver, 152 sniper. Pellets add up as they are.
static func dead(gun: WeaponDef) -> float:
	var push := of(gun)
	return push * 1.15 if gun != null and gun.pellets > 1 else 40.0 * pow(push / 14.0, 0.6)
