class_name UpgradePool
extends RefCounted
## Arena upgrade pool: pure data + deterministic roll. `roll(rng, mods, n)` returns n distinct options
## ({id, name, desc, kind}); `apply(id, mods, ctx)` mutates RunModifiers and returns instant effects for the run to execute
## on the player: {"heal": float, "ammo_mags": float}. Upgrades with `max` stacks drop out of the pool when reached.

const TUNE := preload("res://game/data/arena_rewards.tres")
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
	{"id": &"health_drops", "name": "Field Medic", "desc": "+50% health pickups", "max": 2, "kind": "survive"},
	{"id": &"regen_on", "excludes": &"glass_cannon", "rarity": "Rare", "name": "Second Wind", "desc": "Health regenerates again, but you take +25% damage", "max": 1, "kind": "tradeoff"},
	{"id": &"glass_cannon", "excludes": &"regen_on", "rarity": "Rare", "name": "Glass Cannon", "desc": "+40% damage dealt, +40% damage taken", "max": 2, "kind": "tradeoff"},
	{"id": &"kick_dist", "name": "Long Boots", "desc": "+30% kick distance", "max": 4, "kind": "kick"},
	{"id": &"kick_force", "name": "Steel Toe", "desc": "+30% kick force and damage", "max": 4, "kind": "kick"},
	{"id": &"super_kick", "name": "Super Kick", "desc": "+2 super kicks: x3 force, launches through enemies", "max": 5, "kind": "kick"},
	{"id": &"lash_range", "name": "Longer Whip", "desc": "+25% lash range", "max": 4, "kind": "lash"},
	{"id": &"lash_cd", "name": "Quick Whip", "desc": "-20% lash cooldown", "max": 4, "kind": "lash"},
	{"id": &"slowmo", "name": "Stretched Time", "desc": "+35% slow-mo window on lashed enemies", "max": 3, "kind": "lash"},
	{"id": &"drift", "name": "Power Slide", "desc": "Steer harder and keep slide speed longer", "max": 2, "kind": "movement", "synergy": &"slide_reload"},
	{"id": &"sling", "name": "Slingshot", "desc": "Keep swing momentum longer. Rank 2 needs Power Slide", "max": 2, "kind": "movement", "rank_requires": &"drift", "synergy": &"drift"},
	{"id": &"slide_reload", "name": "Speed Loader", "desc": "Double reload speed while sliding", "max": 1, "kind": "weapon", "rarity": "Rare", "synergy": &"drift"},
	{"id": &"salvage", "name": "Scrap Dealer", "desc": "Trap kills restore a super kick (bank up to 2)", "max": 1, "kind": "kick", "rarity": "Rare", "synergy": &"kick_force"},
]

## These passives are resolved by ArenaProgress only. The Zombie pickup pool
## continues to use the common definitions above.
const ARENA: Array[Dictionary] = [
	{"id": &"wall_relay", "name": "Wallrunner", "desc": "Longer wallruns. Wallrun kills give ¼ mag. Slingshot doubles it.", "max": 1, "kind": "movement", "synergy": &"sling"},
	{"id": &"deadeye", "name": "Deadeye", "desc": "Headshot kills give 15% of a mag. Marksman adds 5 HP.", "max": 1, "kind": "precision", "synergy": &"headshot"},
	{"id": &"heel_hook", "name": "Heel Hook", "desc": "Kick kills give 5 HP. Steel Toe adds a super kick, up to 2.", "max": 1, "kind": "kick", "synergy": &"kick_force"},
]

static func get_option(id: StringName) -> Dictionary:
	for o in POOL + ARENA:
		if o["id"] == id:
			return o
	return {}

static func available(mods: RunModifiers) -> Array:
	var out: Array = []
	for o in POOL:
		if _eligible(o, mods):
			out.append(o)
	return out

static func _eligible(o: Dictionary, m: RunModifiers) -> bool:
	if m.count(o.id) >= o.max or m.count(o.get("excludes", &"")) > 0:
		return false
	return m.count(o.id) == 0 or not o.has("rank_requires") or m.count(o.rank_requires) > 0

static func weight(o: Dictionary, m: RunModifiers) -> float:
	var base := float(o.get("weight", 1.0))
	if o.get("rarity", "Common") == "Rare":
		base *= TUNE.rare_weight
	if o.has("synergy") and m.count(o.synergy) > 0:
		base *= TUNE.synergy_weight
	return base

## `n` distinct options; never two of the same kind when avoidable (variety), deterministic for a given rng state.
static func roll(rng: RandomNumberGenerator, mods: RunModifiers, n := 3, needs: Dictionary = {}) -> Array:
	var avail := available(mods)
	for o in ARENA:
		if _eligible(o, mods):
			avail.append(o)
	if needs.get("hp", 0.0) >= 1.0:
		avail.erase(get_option(&"heal_now"))
	if needs.get("full_ammo", false):
		avail.erase(get_option(&"ammo_refill"))
	var picked: Array = []
	var kinds := {}
	for pass_ in 2:
		while picked.size() < n and not avail.is_empty():
			var cand: Array = avail.filter(func(o: Dictionary) -> bool: return pass_ == 1 or not kinds.has(o["kind"]))
			if cand.is_empty():
				break
			var weights := PackedFloat32Array()
			for candidate: Dictionary in cand:
				var w := weight(candidate, mods)
				if candidate.id == &"heal_now" and needs.get("hp", 1.0) < TUNE.supply_threshold:
					w *= TUNE.offer_weight
				elif candidate.id == &"ammo_refill" and needs.get("low_ammo", false):
					w *= TUNE.offer_weight
				for build in ARENA:
					if candidate.id == build.synergy and mods.count(build.id) > 0:
						w *= TUNE.synergy_weight
				weights.append(w)
			var o: Dictionary = cand[rng.rand_weighted(weights)]
			avail.erase(o)
			kinds[o["kind"]] = true
			var card := o.duplicate()
			card.rarity = o.get("rarity", "Common")
			card.level = mods.count(o.id) + 1
			card.desc = "%s · %d/%d\n%s" % [card.rarity, card.level, o.max, o.desc]
			if ARENA.has(o):
				card.desc += "\nFirst %d triggers per wave" % TUNE.build_triggers
			picked.append(card)
	return picked

static func apply(id: StringName, m: RunModifiers) -> Dictionary:
	var option := get_option(id)
	if option.is_empty():
		return {"unknown": true}
	if not _eligible(option, m):
		return {"blocked": true}
	var fx := {}
	match id:
		&"dmg": m.damage_mult += 0.15
		&"headshot": m.headshot_mult += 0.3
		&"fire_rate": m.fire_rate_mult += 0.12
		&"mag": m.mag_size_mult += 0.25
		&"reload": m.base_reload_speed += 0.2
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
		&"drift", &"sling", &"slide_reload", &"salvage", &"wall_relay", &"deadeye", &"heel_hook": pass
	m.taken.append(id)
	m.update_reload(false)
	return fx
