class_name UpgradePool
extends RefCounted
## Arena upgrade pool: pure data + deterministic roll. `roll(rng, mods, n)` returns n distinct options
## ({id, name, desc, kind}); `apply(id, mods, ctx)` mutates RunModifiers and returns instant effects for the run to execute
## on the player: {"heal": float, "ammo_mags": float}. Upgrades with `max` stacks drop out of the pool when reached.

const POOL: Array[Dictionary] = [
	{"id": &"dmg", "name": "Heavy Rounds", "desc": "+15% weapon damage", "max": 6, "kind": "weapon"},
	{"id": &"headshot", "name": "Marksman", "desc": "+30% headshot damage", "max": 4, "kind": "weapon"},
	{"id": &"fire_rate", "name": "Hair Trigger", "desc": "+12% fire rate", "max": 4, "kind": "weapon"},
	{"id": &"mag", "name": "Extended Mags", "desc": "+25% magazine size", "max": 4, "kind": "weapon"},
	{"id": &"reload", "name": "Quick Hands", "desc": "+20% reload speed", "max": 4, "kind": "weapon"},
	{"id": &"ammo_refill", "name": "Resupply", "desc": "Refill 1.5 magazines now", "max": 99, "kind": "supply"},
	{"id": &"ammo_drops", "name": "Scavenger", "desc": "+40% ammo from kills", "max": 3, "kind": "supply"},
	{"id": &"heal_now", "name": "Patch Up", "desc": "Restore 60 health now", "max": 99, "kind": "supply"},
	{"id": &"max_hp", "name": "Thick Skin", "desc": "+25 max health", "max": 4, "kind": "survive"},
	{"id": &"health_drops", "name": "Field Medic", "desc": "+50% health pickups", "max": 3, "kind": "survive"},
	{"id": &"regen_on", "name": "Second Wind", "desc": "Health regenerates again, but you take +25% damage", "max": 1, "kind": "tradeoff"},
	{"id": &"glass_cannon", "name": "Glass Cannon", "desc": "+40% damage dealt, +40% damage taken", "max": 2, "kind": "tradeoff"},
	{"id": &"kick_dist", "name": "Long Boots", "desc": "+30% kick distance", "max": 4, "kind": "kick"},
	{"id": &"kick_force", "name": "Steel Toe", "desc": "+30% kick force and damage", "max": 4, "kind": "kick"},
	{"id": &"super_kick", "name": "Super Kick", "desc": "+2 super kicks: x3 force, launches through enemies", "max": 5, "kind": "kick"},
	{"id": &"lash_range", "name": "Longer Whip", "desc": "+25% lash range", "max": 4, "kind": "lash"},
	{"id": &"lash_cd", "name": "Quick Whip", "desc": "-20% lash cooldown", "max": 4, "kind": "lash"},
	{"id": &"slowmo", "name": "Stretched Time", "desc": "+35% slow-mo window on lashed enemies", "max": 3, "kind": "lash"},
]

static func get_option(id: StringName) -> Dictionary:
	for o in POOL:
		if o["id"] == id:
			return o
	return {}

static func available(mods: RunModifiers) -> Array:
	var out: Array = []
	for o in POOL:
		if mods.count(o["id"]) < int(o["max"]):
			out.append(o)
	return out

## `n` distinct options; never two of the same kind when avoidable (variety), deterministic for a given rng state.
static func roll(rng: RandomNumberGenerator, mods: RunModifiers, n := 3) -> Array:
	var avail := available(mods)
	var picked: Array = []
	var kinds := {}
	for pass_ in 2:
		while picked.size() < n and not avail.is_empty():
			var cand: Array = avail.filter(func(o: Dictionary) -> bool: return pass_ == 1 or not kinds.has(o["kind"]))
			if cand.is_empty():
				break
			var o: Dictionary = cand[rng.randi() % cand.size()]
			avail.erase(o)
			kinds[o["kind"]] = true
			picked.append({"id": o["id"], "name": o["name"], "desc": o["desc"], "kind": o["kind"]})
	return picked

static func apply(id: StringName, m: RunModifiers) -> Dictionary:
	var fx := {}
	match id:
		&"dmg": m.damage_mult += 0.15
		&"headshot": m.headshot_mult += 0.3
		&"fire_rate": m.fire_rate_mult += 0.12
		&"mag": m.mag_size_mult += 0.25
		&"reload": m.reload_speed_mult += 0.2
		&"ammo_refill": fx["ammo_mags"] = 1.5
		&"ammo_drops": m.ammo_drop_mult += 0.2
		&"heal_now": fx["heal"] = 60.0
		&"max_hp":
			m.max_health_bonus += 25.0
			fx["heal"] = 25.0
		&"health_drops": m.health_drop_mult += 0.2
		&"regen_on":
			m.regen_enabled = true
			m.damage_taken_mult += 0.25
		&"glass_cannon":
			m.damage_mult += 0.4
			m.damage_taken_mult += 0.4
		&"kick_dist": m.kick_distance_mult += 0.3
		&"kick_force": m.kick_force_mult += 0.3
		&"super_kick": m.super_kick_charges += 2
		&"lash_range": m.lash_range_mult += 0.25
		&"lash_cd": m.lash_cooldown_mult *= 0.8
		&"slowmo": m.slowmo_window_mult += 0.35
		_: return {"unknown": true}
	m.taken.append(id)
	return fx
