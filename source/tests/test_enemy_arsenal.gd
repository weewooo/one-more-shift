extends RefCounted

const Drop := preload("res://game/combat/weapon_drop.gd")
const Parts := preload("res://game/data/enemies/enemy_attachments.gd")

func run() -> Array:
	var failures := []
	var assigned := {}
	for name in ["rifleman", "rifleman_b", "flanker", "shotgunner", "marksman", "marksman_dmr", "heavy", "sentinel", "rusher"]:
		var cfg := load("res://game/data/enemies/%s.tres" % name) as EnemyConfig
		if cfg.melee_range > 0.0:
			continue
		var id := cfg.weapon
		assigned[id] = true
		if not EnemySkin.GUNS.has(id) or not EnemySkin.GRIP_OFFSET.has(id) or not EnemySkin.SUPPORT_REACH.has(id):
			failures.append("missing enemy grip for %s" % id)
			continue
		var offered := {}
		for sample in 128:
			for part in Parts.select_parts(cfg, sample):
				offered[part] = true
		if not offered.has_all(EnemySkin.Mods.IDS):
			failures.append("unavailable workshop part for %s" % id)
		var ids := Parts.select_parts(cfg, 42)
		var drop := Drop.new()
		drop.offer(id, Vector3.ZERO, ids)
		if drop.weapon == null or drop.weapon.id != id or ids.size() != 2 or EnemySkin.Mods.ids_of(drop.weapon) != ids:
			failures.append("equipment and pickup differ for %s" % id)
		drop.free()
		var gear := EnemySkin.gun(id, ["extension", "wrap"])
		var tip := gear.find_child("Muzzle", true, false) as Node3D
		var far := gear.find_child("DistantWeapon", true, false) as MeshInstance3D
		var stock := EnemySkin.gun(id)
		var bare := stock.find_child("Muzzle", true, false) as Node3D
		if tip == null or bare == null or tip.position.z >= bare.position.z or far == null:
			failures.append("missing muzzle extension on %s" % id)
		elif absf(far.get_aabb().position.z + far.position.z - tip.position.z) > 0.001:
			failures.append("LOD and muzzle disagree on %s" % id)
		gear.free()
		stock.free()
		if id in [&"dmr", &"lmg"]:
			if not is_equal_approx(1.0 / cfg.fire_rate, Loadout.def_for(id).fire_interval):
				failures.append("wrong cadence for %s" % id)
		if id == &"carbine":
			var c3 := Loadout.def_for(id)
			if cfg.burst_min != c3.burst_size or cfg.burst_max != c3.burst_size or not is_equal_approx(1.0 / cfg.fire_rate, c3.fire_interval):
				failures.append("sentinel burst differs from C3")
		if id == &"revolver" and cfg.burst_max != 1:
			failures.append("grenadier cannot fire automatic revolver bursts")
	if not assigned.has_all(Loadout.WEAPONS):
		failures.append("a player weapon has no matching enemy")
	return failures
