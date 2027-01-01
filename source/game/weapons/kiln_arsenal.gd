extends RefCounted
## Zombie-only catalog. A tier is a property of the installed receiver.
## Build from pristine stock so perks and earlier tiers never compound.
const SPECIAL := {
	&"pistol": preload("res://game/data/weapons/pistol.tres"),
	&"kiln_arc": preload("res://game/data/weapons/kiln_arc.tres"),
	&"kiln_scatter": preload("res://game/data/weapons/kiln_scatter.tres"),
	&"tacker": preload("res://game/data/weapons/tacker.tres"),
}
const COST := [0, 2500, 5000]
const DAMAGE := [1.0, 1.75, 3.0]
const CAPACITY := [1.0, 1.25, 1.5]
const HANDLING := [1.0, 0.90, 0.80]
const TIER := &"kiln_tier"

static func effect(id: StringName) -> StringName:
	match id:
		&"kiln_arc":
			return &"chain_spark"
		&"kiln_scatter":
			return &"hot_pellets"
	return &""

## One sentence with the real numbers: what the gun does beyond its bullets. "" for all others.
static func about(id: StringName, level := 0) -> String:
	var t: Resource = preload("res://game/combat/kiln_hits.gd").tune
	match id:
		&"kiln_arc":
			return "Stuns, then jumps to %d more enemies for %d damage each" % [t.arc_jumps, t.arc_damage[level]]
		&"kiln_scatter":
			return "Burns for %d damage in %s s and spreads by touch" % [t.burn_damage[level] * t.burn_ticks, String.num(t.burn_seconds(), 1).trim_suffix(".0")]
	return ""

static func stock(id: StringName) -> WeaponDef:
	var template := SPECIAL.get(id) as WeaponDef
	if template == null and Loadout.can_carry(id):
		template = load(Loadout.def_path(id)) as WeaponDef
	if template == null:
		return null
	var gun := template.duplicate(true) as WeaponDef
	gun.set_meta(TIER, 0)
	gun.reserve_max = preload("res://game/modes/survival_rules.gd").TUNE.reserves.get(id, gun.reserve_max)
	return gun

static func tier(gun: WeaponDef) -> int:
	return clampi(int(gun.get_meta(TIER, 0)), 0, COST.size() - 1) if gun else 0

static func quote(gun: WeaponDef, slot: int) -> Dictionary:
	if gun == null or (gun.id not in SPECIAL and not Loadout.can_carry(gun.id)):
		return {}
	var next := tier(gun) + 1
	if next >= COST.size():
		return {}
	return {"name": gun.display_name, "cost": COST[next], "slot": slot, "tier": next, "gun": gun}

static func upgrade(gun: WeaponDef) -> WeaponDef:
	if gun == null:
		return null
	var next := tier(gun) + 1
	if next >= COST.size():
		return null
	var upgraded := stock(gun.id)
	if upgraded == null:
		return null
	upgraded.set_meta(TIER, next)
	var floor_: float = preload("res://game/modes/survival_rules.gd").TUNE.refit_floor[next]
	upgraded.damage = maxf(upgraded.damage * DAMAGE[next], floor_ / upgraded.pellets)
	upgraded.mag_size = ceili(upgraded.mag_size * CAPACITY[next])
	upgraded.reserve_max = ceili(upgraded.reserve_max * CAPACITY[next])
	upgraded.recoil_pitch *= HANDLING[next]
	upgraded.recoil_yaw *= HANDLING[next]
	upgraded.spread_hip *= HANDLING[next]
	upgraded.spread_move *= HANDLING[next]
	upgraded.reload_time *= HANDLING[next]
	upgraded.sprint_raise_time *= HANDLING[next]
	return upgraded

## Refit in place to preserve the same slot and cooldown. A paid refit
## supersedes a pending reload. Frozen plans must not add another magazine.
static func install(slot: WeaponState, upgraded: WeaponDef) -> bool:
	if upgraded == null or upgraded.id != slot.def.id or tier(upgraded) != tier(slot.def) + 1:
		return false
	slot.interrupt_burst()
	slot.def = upgraded
	slot.mag = slot.mag_cap()
	slot.reserve = upgraded.reserve_max
	slot.reloading = false
	slot.reload_left = 0.0
	slot.reload_total = 0.0
	slot.reload_rounds = 0
	return true

static func mark_hit(gun: WeaponDef, info: Dictionary) -> void:
	info["kiln_tier"] = tier(gun)
	var effect_id := effect(gun.id)
	if effect_id != &"":
		info["kiln_effect"] = effect_id
