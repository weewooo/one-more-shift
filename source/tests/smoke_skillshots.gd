extends Node
## T3.6 / T5.1a integration (headless, real scene): skillshot awards from real kicks and shots, ammo reward, HUD feed rules,
## model viewmodels (selected sight, shader materials, ADS alignment for both optics, revolver cylinder/reload, pump cycle).
## godot --headless --path . res://tests/smoke_skillshots.tscn

const U := preload("res://tests/combat_util.gd")
var fails: Array = []
var got: Array[Dictionary] = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _ids() -> Array:
	return got.map(func(a: Dictionary) -> String: return str(a["id"]))

func _ready() -> void:
	# Start from the fresh loadout without reading or writing user://loadout.cfg.
	Loadout.reset(false)
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	var player: Player = await U.settle(self, main)
	GameSettings.set_value(&"aim_assist", false, false)
	var room := main.get_node("TestRoom")
	var h := player.weapon_holder
	Events.skillshot.connect(func(a: Dictionary) -> void: got.append(a))
	await _kick_into_spikes(player, room, h, main)
	await _lashed_headshot(player, room, h)
	await _feed(main)
	await _views(player, h)
	# Let the final shot decay before Godot tears down the audio driver.
	await get_tree().create_timer(1.0).timeout
	if fails.is_empty():
		print("SMOKE SKILLSHOTS PASSED (awards %d, total %d)" % [player.skillshots.awards, player.skillshots.total])
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE SKILLSHOTS FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

func _kick_into_spikes(player: Player, room: Node, h: WeaponHolder, main: Node) -> void:
	var d := room.get_node("Dummy1") as TargetDummy   # (2, 0, -16), spike wall behind it at z -19.1
	for s in h.states:
		s.reserve = 0
	U.place(player, Vector3(2, 0.1, -14.2))
	await U.wait(self, 10)
	U.aim(player, d.aim_point())
	got.clear()
	_check(player.kick.try_kick(), "kick did not reach the dummy")
	await U.seconds(self, 2.0)
	_check(not d.damageable.alive, "kicked dummy must die on the spikes (health %.0f)" % d.damageable.health)
	_check(_ids().has("spike_dinner"), "kick into spikes must award spike_dinner, got %s" % [_ids()])
	_check(not _ids().has("dome_shot"), "no headshot award on a kick kill")
	var paid := 0
	for a in got:
		paid += int(a["points"])
		_check(a.has("ammo") and a.has("total"), "award payload needs ammo and total")
	_check(paid >= 100 and player.skillshots.total >= 100, "spike dinner pays 100 points (paid %d)" % paid)
	_check(h.states[0].reserve > 0 and h.states[1].reserve > 0, "points must refill both weapons' reserve (%d/%d)" % [h.states[0].reserve, h.states[1].reserve])
	var feed: SkillshotFeed = main.get_node("UI").feed
	_check(feed.total >= 100, "feed total tracked for the pause menu")
	await U.seconds(self, 5.0)

func _lashed_headshot(player: Player, room: Node, h: WeaponHolder) -> void:
	var d := room.get_node("Dummy0") as TargetDummy   # (-4, 0, -14)
	for i in 30:
		if d.mode == TargetDummy.Mode.STAND and d.damageable.alive:
			break
		await U.seconds(self, 1.0)
	U.place(player, Vector3(-4, 0.1, -8))
	await U.wait(self, 10)
	U.aim(player, d.aim_point())
	_check(player.lash.try_fire(), "lash did not fire")
	await U.seconds(self, 0.7)
	_check(d.is_suspended(), "lashed dummy must hang in the air")
	var head: Hitbox = null
	for n in d.find_children("*", "Hitbox", true, false):
		if (n as Hitbox).zone == WeaponDef.Zone.HEAD:
			head = n
	_check(head != null, "dummy has no head hitbox")
	if head == null:
		return
	h.states[0].mag = 6
	h.states[0].cooldown = 0.0
	U.aim(player, head.global_position)
	got.clear()
	h._fire_buffer = 0.3
	h._try_fire()
	await U.seconds(self, 0.3)
	_check(not d.damageable.alive, "headshot on the lashed dummy must kill it")
	_check(_ids().has("skeet"), "headshot of a lashed (airborne) dummy must award skeet, got %s" % [_ids()])
	_check(_ids().has("dome_shot") and _ids().has("reel_and_deal"), "stacked awards missing: %s" % [_ids()])
	await U.seconds(self, 1.0)

func _feed(main: Node) -> void:
	var feed: SkillshotFeed = main.get_node("UI").feed
	feed.entries.clear()
	var scorer := SkillshotScorer.new()
	var result := scorer.score({"source": "hazard", "hazard_id": 25,
			"tags": ["kick", "valve_shot", "steam_jet", "environment:electric"]}, 0.0)
	for award in result:
		feed.push(award)
	_check(feed.entries.size() == 1, "Valve chain must occupy one HUD entry")
	if feed.entries.size() == 1:
		var entry: Dictionary = feed.entries[0]
		_check(entry.points == 465 and entry.name == "DOUBLE BOILER" and entry.kind == "electric"
				and entry.cause == "KICK > SHOOT VALVE > STEAM JET > ELECTRIC", "HUD must show the exact chain and payout")
		feed.push({"name": "Second", "sound": &"kill_confirm"})
		var queued := feed.entries.back() as Dictionary
		_check(queued.delay > 0.0 and SkillshotFeed.take_cue(queued) == &"", "Queued award played before its caption")
		queued.age = queued.delay
		_check(SkillshotFeed.take_cue(queued) == &"kill_confirm", "Missing cue on first visible frame")
		_check(SkillshotFeed.take_cue(queued) == &"", "Award sound repeated")
		entry.age = entry.delay + entry.life
		_check(SkillshotFeed.take_cue(entry) == &"", "Expired award played late")
	feed.entries.clear()
	for i in 5:
		feed.push({"name": "Test %d" % i, "points": 10, "ammo": 1, "total": 100})
	_check(feed.visible_count() == 3, "feed shows at most 3 entries (%d)" % feed.visible_count())
	await get_tree().create_timer(SkillshotFeed.LIFE + 0.3).timeout
	_check(feed.visible_count() == 0, "feed entries must fade out after %.1f s (%d left)" % [SkillshotFeed.LIFE, feed.visible_count()])

func _mesh_mats_ok(root: Node, bad: Array) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			# the shells of the reload carry theirs as an override of the whole mesh
			if not ((mi.material_override if mi.material_override != null else mi.get_surface_override_material(i)) is ShaderMaterial):
				bad.append("%s/%d" % [mi.name, i])
	for c in root.get_children():
		_mesh_mats_ok(c, bad)

func _views(player: Player, h: WeaponHolder) -> void:
	var rv := h.views[0]
	var pv := h.views[1]
	_check(rv.style == &"revolver" and pv.style == &"pump", "view styles revolver/pump")
	var dot := rv.model.find_child("RedDotSight", true, false) as Node3D
	_check(rv.optic == &"red_dot" and h.defs[0].optic == rv.optic, "fresh revolver must select red dot")
	_check(dot != null and dot.visible, "fresh red dot must have a visible housing")
	var legacy := ConfigFile.new()
	_check(Loadout._stored_optic(legacy, &"revolver") == &"iron", "legacy implicit iron choice")
	for optic in [&"iron", &"red_dot"]:
		legacy.set_value("optics", "revolver", String(optic))
		_check(Loadout._stored_optic(legacy, &"revolver") == optic, "preserve explicit revolver optic")
	var bad: Array = []
	_mesh_mats_ok(rv.model, bad)
	_mesh_mats_ok(pv.model, bad)
	_check(bad.is_empty(), "model surfaces without the viewmodel shader: %s" % [bad])
	for v in h.views:
		for opt in [&"iron", &"red_dot"]:
			v.set_optic(opt)
			var sp: Vector3 = v.ads_pos() + v.sight_local()
			_check(absf(sp.x) < 0.0005 and absf(sp.y) < 0.0005, "%s/%s sight off centre (%.4f, %.4f)" % [v.style, opt, sp.x, sp.y])
		v.set_optic(&"iron")
	rv.set_optic(&"red_dot")
	_check(dot.visible, "red_dot optic must show the sight")
	_check(rv.sight_local().is_equal_approx(rv.model.position + rv.model.basis * (rv.model.find_child("SightPoint_RedDot", true, false) as Node3D).position), "red dot ADS must use SightPoint_RedDot")
	rv.set_optic(&"iron")
	_check(not dot.visible, "iron optic hides the sight again")
	_check(rv.muzzle_local().z < -0.2 and pv.muzzle_local().z < -0.3, "muzzle flash must sit at the muzzle node")
	# revolver: cylinder +60 deg per shot, trigger and hammer move
	var ra := rv.anim as RevolverAnim
	h.states[0].mag = 6
	h.states[0].reserve = 36
	h.states[0].cooldown = 0.0
	var z0 := ra.cylinder.rotation.z
	h._fire_buffer = 0.3
	h._try_fire()
	await get_tree().create_timer(0.3).timeout
	_check(absf(ra.cylinder.rotation.z - z0 - TAU / 6.0) < 0.02, "cylinder must index 60 deg per shot (%.3f)" % (ra.cylinder.rotation.z - z0))
	# revolver reload: cylinder swings out, rounds ejected, closes again
	await get_tree().create_timer(0.5).timeout
	h.states[0].mag = 2
	_check(h._start_reload(), "reload should start")
	var home := ra._cyl_home
	var max_out := 0.0
	var ejected := false
	var t0 := Time.get_ticks_msec()
	while h.state().reloading and Time.get_ticks_msec() - t0 < 4000:
		await get_tree().process_frame
		max_out = maxf(max_out, home.x - ra.cylinder.position.x)
		ejected = ejected or not ra.rounds[5].visible
	_check(max_out > 0.04, "reload must swing the cylinder out (%.3f m)" % max_out)
	_check(ejected, "reload must eject the spent rounds")
	await get_tree().create_timer(0.3).timeout
	_check(ra.cylinder.position.is_equal_approx(home) and ra.rounds[5].visible, "cylinder must close and show the rounds again")
	_check(h.states[0].mag == 6, "reload filled the mag")
	# pump: forend slides back and returns after a shot
	h._swap(1)
	await get_tree().create_timer(0.4).timeout
	var pa := pv.anim as PumpAnim
	h.states[1].cooldown = 0.0
	h._fire_buffer = 0.3
	h._try_fire()
	var travel := 0.0
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 900:
		await get_tree().process_frame
		travel = maxf(travel, pa.pump.position.z - pa._pump_home.z)
	_check(travel > PumpAnim.TRAVEL * 0.8, "pump must slide back after a shot (%.3f)" % travel)
	_check(absf(pa.pump.position.z - pa._pump_home.z) < 0.003, "pump must be forward again after the cycle")
	h._swap(0)
