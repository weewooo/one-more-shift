extends Node
## Playtest probe: time-to-kill and shots-to-kill per weapon x distance x enemy type x aim zone, with real player shots
## (camera ray, real spread, real pellets, real fire interval + reload) against standing enemies (AI off so the numbers are
## comparable; armor/helmet apply). TTK = time from the first trigger pull to death; a fresh full magazine per trial.
## Run: godot --headless --path . --fixed-fps 120 --audio-driver Dummy res://tests/playtest/pt_ttk.tscn
## Writes docs/reports/playtest/ttk.json + ttk.md. Exit 1 when the pump loses to the revolver at close range.

const U := preload("res://tests/playtest/pt_util.gd")
const DT := 1.0 / 120.0
const ENEMY_POS := Vector3(-8, 0, 15)
const DISTS := [3.0, 6.0, 10.0, 15.0, 20.0, 30.0]
const VARIANTS := ["rifleman", "heavy", "shotgunner", "flanker", "rusher"]
const ZONES := ["body", "head"]

var arena: EnemyArena
var player: Player
var rows: Array = []
var issues: Array = []

func _ready() -> void:
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await U.frames(self, 60)
	player = arena.get_node("Player") as Player
	var h := player.weapon_holder
	var weapons: Array = []
	for i in h.states.size():
		weapons.append(i)
	for wi in weapons:
		h._swap(wi)
		await U.frames(self, 60)
		var def: WeaponDef = h.state().def
		var trials := 1 if def.pellets <= 1 and def.spread_hip <= 0.0 else 6
		for v in VARIANTS:
			for zone in ZONES:
				for d in DISTS:
					if d > def.range_m:
						continue
					var ttk: Array = []
					var stk: Array = []
					var dps: Array = []
					var fails := 0
					for k in trials:
						var res: Dictionary = await _trial(def, v, zone, d)
						if res["killed"]:
							ttk.append(res["ttk"])
							stk.append(res["shots"])
						else:
							fails += 1
						dps.append(res["dmg_per_shot"])
					var row := {"weapon": String(def.id), "enemy": v, "zone": zone, "dist": d, "trials": trials, "not_killed": fails,
							"ttk": U.stats(ttk), "shots": U.stats(stk), "dmg_per_shot": U.stats(dps)}
					rows.append(row)
					print("PT TTK %s %s %s %4.0fm ttk=%s shots=%s dmg/shot=%s" % [def.id, v, zone, d, row["ttk"].get("median", "-"),
							row["shots"].get("median", "-"), row["dmg_per_shot"].get("median", "-")])
	_judge()
	var path := U.write_json("ttk", {"probe": "ttk", "rows": rows, "issues": issues, "weapons": _weapon_table()})
	U.write_text("ttk.md", _markdown())
	for i in issues:
		print("PT ISSUE ", JSON.stringify(i))
	print("PT TTK rows=%d issues=%d -> %s" % [rows.size(), issues.size(), path])
	get_tree().quit(1 if not issues.is_empty() else 0)

func _weapon_table() -> Array:
	var out: Array = []
	for s in player.weapon_holder.states:
		var d: WeaponDef = s.def
		out.append({"id": String(d.id), "damage": d.damage, "pellets": d.pellets, "max_per_shot": d.damage * d.pellets,
				"head_mult": d.head_multiplier, "fire_interval": d.fire_interval, "spread_hip": d.spread_hip, "mag": d.mag_size,
				"reload": d.reload_time, "range": d.range_m, "max_dps": snappedf(d.damage * d.pellets / d.fire_interval, 0.1)})
	return out

func _head(e: Rifleman) -> Vector3:
	var i := e.skeleton.find_bone(U.P + "Head")
	return e.skeleton.global_transform * e.skeleton.get_bone_global_pose(i).origin + Vector3(0, 0.08, 0)

func _trial(def: WeaponDef, variant: String, zone: String, dist: float) -> Dictionary:
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	e.variant = StringName(variant)
	e.ai_enabled = false
	arena.add_child(e)
	e.global_position = ENEMY_POS
	e.rotation.y = PI * 0.5
	e.home = ENEMY_POS
	U.place(player, ENEMY_POS + Vector3(-dist, 0.1, 0), U.yaw_of(Vector3(1, 0, 0)))
	U.godmode(player)
	var s := player.weapon_holder.state()
	s.cancel_reload()
	s.mag = def.mag_size
	s.reserve = def.reserve_max
	s.cooldown = 0.0
	await U.frames(self, 40)
	var shots := 0
	var frames := 0
	var started := false
	var hp0 := e.damageable.health
	while shots < 40 and frames < int(30.0 / DT):
		if e.is_dead() or not e.damageable.alive:
			break
		if s.can_fire():
			U.aim(player, _head(e) if zone == "head" else e.aim_point())
			U.tap(&"fire")
			started = true
			shots += 1
		elif s.mag == 0 and not s.reloading:
			s.reserve = def.reserve_max
			U.tap(&"reload")
		await get_tree().physics_frame
		U.godmode(player)
		if started:
			frames += 1
	var killed := not e.damageable.alive
	var res := {"killed": killed, "shots": shots, "ttk": snappedf(maxf(0.0, (frames - 1) * DT), 0.001),
			"dmg_per_shot": snappedf((hp0 - e.damageable.health) / maxf(shots, 1), 0.1)}
	if is_instance_valid(e):
		e.queue_free()
	await U.frames(self, 3)
	return res

func _row(w: String, v: String, z: String, d: float) -> Dictionary:
	for r in rows:
		if r["weapon"] == w and r["enemy"] == v and r["zone"] == z and is_equal_approx(r["dist"], d):
			return r
	return {}

func _judge() -> void:
	for v in VARIANTS:
		for d in [3.0, 6.0]:
			var rv := _row("revolver", v, "body", d)
			var rp := _row("pump", v, "body", d)
			if rv.is_empty() or rp.is_empty() or rv["ttk"].get("n", 0) == 0 or rp["ttk"].get("n", 0) == 0:
				continue
			if rp["ttk"]["median"] > rv["ttk"]["median"] + 0.01:
				issues.append({"kind": "PUMP_WEAKER_THAN_REVOLVER_CLOSE", "enemy": v, "dist": d,
						"msg": "%s at %.0f m: pump body TTK %.2f s (%s shots) vs revolver %.2f s (%s shots)" % [v, d, rp["ttk"]["median"],
						rp["shots"]["median"], rv["ttk"]["median"], rv["shots"]["median"]]})
		var p10 := _row("pump", v, "body", 10.0)
		if not p10.is_empty() and p10["shots"].get("median", 0.0) > 2.0:
			issues.append({"kind": "PUMP_FALLS_OFF_TOO_EARLY", "enemy": v, "dist": 10.0,
					"msg": "%s at 10 m needs %s pump body shots (median)" % [v, p10["shots"]["median"]]})

func _markdown() -> String:
	var t := "# TTK probe (body / head, median of trials)\n\n"
	for w in _weapon_table():
		t += "- **%s**: %s x %s dmg (max %s/shot), head x%s, %.2f s/shot, max DPS %s, spread %s deg, mag %s, reload %ss\n" % [w["id"], w["pellets"],
				w["damage"], w["max_per_shot"], w["head_mult"], w["fire_interval"], w["max_dps"], w["spread_hip"], w["mag"], w["reload"]]
	t += "\n| weapon | enemy | zone | " + " | ".join(PackedStringArray(DISTS.map(func(d: float) -> String: return "%dm" % int(d)))) + " |\n"
	t += "|---|---|---|" + "---|".repeat(DISTS.size()) + "\n"
	for w in ["revolver", "pump"]:
		for v in VARIANTS:
			for z in ZONES:
				var cells: Array = []
				for d in DISTS:
					var r := _row(w, v, z, d)
					if r.is_empty() or r["ttk"].get("n", 0) == 0:
						cells.append("-")
					else:
						cells.append("%.2fs/%s" % [r["ttk"]["median"], r["shots"]["median"]])
				t += "| %s | %s | %s | %s |\n" % [w, v, z, " | ".join(PackedStringArray(cells))]
	t += "\nCell = TTK seconds / shots. Issues: %d\n" % issues.size()
	for i in issues:
		t += "- %s: %s\n" % [i["kind"], i["msg"]]
	return t
