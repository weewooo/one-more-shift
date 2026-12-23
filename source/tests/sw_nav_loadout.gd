extends Node
## First sample a normal Endless run. Then verify all equipped and dropped weapons in isolation.
const Mods = preload("res://game/weapons/attachment_catalog.gd")
const Parts = preload("res://game/data/enemies/enemy_attachments.gd")
var seen := {}
var guns := {}
var failures: Array = []

func _ready() -> void:
	GameSettings.apply_difficulty(1, false)
	var endless := preload("res://game/world/gen/endless_rooms.tscn").instantiate()
	endless.set("seed_override", 42)
	add_child(endless)
	var bot := TestBot.new()
	bot.duration = 17.0
	bot.autoquit = false
	bot.out_path = "user://bot/loadout.json"
	bot.name = "TestBot"
	get_tree().root.add_child.call_deferred(bot)
	var enc := endless.get("encounters") as ChunkEncounters
	while not bot._done:
		await get_tree().physics_frame
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if not e is Rifleman or seen.has(e.get_instance_id()):
				continue
			seen[e.get_instance_id()] = true
			guns[e.config.weapon] = int(guns.get(e.config.weapon, 0)) + 1
			if e.variant != e.config.role or e.config.role not in [&"rifleman", &"shotgunner", &"rusher"]:
				failures.append("Unexpected opening role " + str(e.config.role))
			print("LOADOUT live ", e.config.role, " ", e.config.weapon, " ", e.config.model_path.get_file(), " ", e.attachment_ids)
	print("LOADOUT sample ", seen.size(), " spawned=", enc.total_spawned, " halls=", enc.hall_stats)
	if not guns.has_all([&"smg", &"pump", &"ar"]):
		failures.append("Insufficient opening variety " + str(guns))
	failures.append_array(preload("res://tests/test_encounter_plan.gd").new().run())
	var probe := ChunkEncounters.new()
	probe.streamer = enc.streamer
	for kind in [&"rifleman", &"grenadier", &"heavy", &"shotgunner", &"flanker", &"marksman", &"rusher", &"daily"]:
		var daily: bool = kind == &"daily"
		if daily:
			DailySeed.begin(get_tree())
			kind = &"rifleman"
		var holder := Node3D.new()
		add_child(holder)
		var data := {"container": holder, "plan": {"kinds": [kind], "hall": 8, "bounty_slot": -1, "hot": false}, "spawned": 0}
		var rng := RandomNumberGenerator.new()
		rng.seed = 44
		probe._spawn(-1, data, {"pos": Vector3(20, 0, 0)}, rng)
		var enemy := holder.get_child(0) as Rifleman
		var weapon := enemy.config.weapon
		var gear := enemy._gear.scene_file_path.get_file()
		if weapon != &"knife":
			var ids := enemy.attachment_ids
			if ids.size() != (0 if daily else 2) or Mods.sanitize(weapon, ids) != ids:
				failures.append("Invalid attachment pair " + str(kind))
			if enemy._gear.get_meta(&"attachment_ids") != ids or enemy._gear.get_meta(&"weapon_id") != weapon:
				failures.append("Mismatched visible equipment " + str(kind))
			if enemy.config.damage != enemy._base_config.damage:
				failures.append("Attachment changed damage")
			if not daily:
				var available := {}
				for sample in 128:
					for part in Parts.select_parts(enemy.config, sample):
						available[part] = true
				if not available.has_all(Mods.IDS) or ids != Parts.select_parts(enemy.config, enemy.equipment_seed):
					failures.append("Missing choices or unstable assignment " + str(kind))
		enemy._drop_weapon({})
		var offer: Variant = enemy._drop.get("weapon") if is_instance_valid(enemy._drop) else null
		print("ROLE ", kind, " actual=", enemy.config.role, " weapon=", weapon, " model=", gear, " drop=", offer.id if offer else "prop")
		if weapon == &"knife":
			if offer != null or not enemy.has_dropped_weapon():
				failures.append("Incorrect knife drop")
		elif offer == null or offer.id != weapon or Mods.ids_of(offer) != enemy.attachment_ids:
			failures.append("Mismatched drop " + str(kind))
		if enemy.config.role != kind or (kind == &"marksman" and (weapon != &"sniper" or not gear.contains("sniper") or enemy._gear.find_child("Scope", true, false) == null)):
			failures.append("Mismatched role or optic " + str(kind))
		SquadBoard._boards.erase(holder.get_instance_id())
		holder.free()
		if daily:
			DailySeed.clear(get_tree())
	probe.free()
	for seed_ in [42, 1234, 99, 7]:
		var last_marks := 0
		for depth in 100:
			var marks := 0
			for lane in ["A", "B"]:
				var plan := EncounterPlan.plan(seed_, depth, depth, 6, lane)
				marks += plan.kinds.count(&"marksman")
			if marks + last_marks > 1:
				failures.append("Sniper stacking")
			last_marks = marks
	print("LOADOUT live weapons ", guns)
	print("LOADOUT ", "PASS" if failures.is_empty() else "FAIL", " failures=", failures)
	AudioDirector.quit_game(0 if failures.is_empty() else 1)
