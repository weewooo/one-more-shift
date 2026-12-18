extends Node
## Hazards + ragdoll behaviour: spikes kill, wall impacts, dummy-to-dummy chain, barrel chain + weapon shot on a barrel,
## kicked barrel, ragdoll integrity / recovery, dead-ragdoll budget. godot --headless --path . res://tests/smoke_hazards.tscn

const U := preload("res://tests/combat_util.gd")
var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _ready() -> void:
	Loadout.reset(false) # One revolver shot exceeds barrel health regardless of the owner’s loadout.
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	var player: Player = await U.settle(self, main)
	var room := main.get_node("TestRoom")
	var rec := U.Rec.new()
	var tun := load("res://game/data/default_combat.tres") as CombatTuning
	tun.dead_fade_after = 2.0
	await _spikes(room, rec)
	await _wall(room, rec)
	await _chain(room, rec)
	await _integrity(room)
	await _barrels(player, room, rec)
	await _kicked_barrel(player, room, rec)
	await _barrel_combo(player, room, rec)
	await _budget(room, tun)
	if fails.is_empty():
		print("SMOKE HAZARDS PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE HAZARDS FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

func _spikes(room: Node, rec: U.Rec) -> void:
	var d := room.get_node("Dummy1") as TargetDummy   # (2, 0, -16), spike wall at z -19.1
	d.launch(Vector3(0, 4, -16), {"tags": ["kick"]})
	await U.seconds(self, 2.0)
	_check(not d.damageable.alive, "dummy launched into the spike wall must die (health %.0f)" % d.damageable.health)
	_check(rec.has_tag(rec.kills, d, "environment:spikes") and rec.has_tag(rec.kills, d, "kick"), "kill must carry kick + environment:spikes")
	await U.seconds(self, 4.0)

func _wall(room: Node, rec: U.Rec) -> void:
	var d := room.get_node("Dummy3") as TargetDummy   # (-14, 0, -4)
	d.launch(Vector3(-20, 3, 0), {"tags": ["kick"]})
	await U.seconds(self, 1.5)
	_check(rec.has_tag(rec.hits, d, "environment:wall"), "wall impact must emit hit with environment:wall")
	_check(d.damageable.health < 100.0 or not d.damageable.alive, "wall impact must damage (health %.0f)" % d.damageable.health)
	await U.seconds(self, 6.0)

func _chain(room: Node, rec: U.Rec) -> void:
	var a := room.get_node("Dummy4") as TargetDummy   # (-12, 0, 10)
	var b := room.get_node("Dummy0") as TargetDummy
	for x in [a, b]:
		for i in 20:
			if x.mode == TargetDummy.Mode.STAND and x.damageable.alive:
				break
			await U.seconds(self, 1.0)
	b.global_position = a.global_position + Vector3(0, 0, 3.0)
	await U.wait(self, 3)
	a.launch(Vector3(0, 2, 18), {"tags": ["lash"]})
	await U.seconds(self, 0.6)
	_check(b.is_launched() or b.mode != TargetDummy.Mode.STAND, "launched body hitting another dummy must launch it")
	_check(rec.has_tag(rec.hits, b, "dummy_collision"), "chain hit must carry dummy_collision")
	await U.seconds(self, 6.0)
	b.global_position = Vector3(-4, 0, -14)

func _integrity(room: Node) -> void:
	var d := room.get_node("Dummy2") as TargetDummy
	for i in 20:
		if d.mode == TargetDummy.Mode.STAND and d.damageable.alive:
			break
		await U.seconds(self, 1.0)
	d.launch(Vector3(6, 7, 3), {"tags": ["kick"]})
	var worst := 0.0
	for i in 200:
		await U.wait(self, 6)
		if d.mode == TargetDummy.Mode.STAND:
			break
		var c := d._parts[1].global_position
		_check(c.is_finite(), "ragdoll position went NaN")
		for p in d._parts:
			worst = maxf(worst, p.global_position.distance_to(c))
	_check(worst < 2.2, "ragdoll pieces drifted %.2f m apart (joints broken?)" % worst)
	_check(d.mode == TargetDummy.Mode.STAND and d.damageable.alive, "alive launched dummy must recover (mode %d)" % d.mode)
	await U.seconds(self, 1.0)

func _find_barrels(room: Node) -> Array:
	var out: Array = []
	for n in room.get_children():
		if n is ExplosiveBarrel:
			out.append(n)
	return out

func _barrels(player: Player, room: Node, rec: U.Rec) -> void:
	var bs := _find_barrels(room)
	_check(bs.size() >= 3, "test room needs 3 barrels")
	var a := bs[0] as ExplosiveBarrel   # (7, .55, -6)
	var b := bs[1] as ExplosiveBarrel   # (8.15, .55, -6)
	var d := room.get_node("Dummy2") as TargetDummy
	d.global_position = Vector3(7.5, 0, -8.5)
	await U.wait(self, 3)
	U.place(player, Vector3(7.0, 0.1, 2.0))
	await U.wait(self, 10)
	var h := player.weapon_holder
	await U.weapon_ready(self, h)
	U.aim(player, a.global_position)
	h._shoot(h.state().def)
	await U.seconds(self, 0.6)
	_check(not a.damageable.alive, "shot barrel must explode")
	_check(not b.damageable.alive, "barrel next to it must chain-explode")
	_check(rec.has_tag(rec.hits, d, "environment:explosion"), "dummy in the blast needs environment:explosion")
	_check(d.is_launched() or not d.damageable.alive or d.mode != TargetDummy.Mode.STAND, "blast must launch the dummy")
	await U.seconds(self, 10.0)
	_check(a.damageable.alive and a.visible, "barrel respawns after the timer")
	d.global_position = Vector3(8, 0, -12)

func _kicked_barrel(player: Player, room: Node, rec: U.Rec) -> void:
	var c := _find_barrels(room)[2] as ExplosiveBarrel   # (-2, .55, -12.5)
	c.global_position = Vector3(-2, 0.55, -12.5)
	U.place(player, Vector3(-2, 0.1, -10.9))
	await U.wait(self, 10)
	U.aim(player, c.global_position)
	player.kick.cooldown = 0.0
	player.kick.try_kick()
	await U.seconds(self, 3.0)
	_check(not c.damageable.alive or not c.visible, "kicked barrel must explode on a hard impact")
	_check(rec.has_tag(rec.hits, c, "kick"), "kicked barrel events carry the kick tag")

func _barrel_combo(player: Player, room: Node, rec: U.Rec) -> void:
	var barrel := ExplosiveBarrel.new()
	barrel.respawn_time = 1.3
	barrel.position = Vector3(1, 0.55, 1)
	room.add_child(barrel)
	U.place(player, Vector3(1, 0.1, -0.6))
	await U.wait(self, 15)
	U.aim(player, barrel.global_position)
	var witness := TargetDummy.new()
	witness.position = Vector3(2.6, 0, 6)
	room.add_child(witness)
	var stop := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var wall := BoxShape3D.new()
	wall.size = Vector3(3.2, 4, 0.35)
	shape.shape = wall
	stop.add_child(shape)
	stop.position = Vector3(1, 2, 9.0)
	room.add_child(stop)
	var start := barrel.global_position
	_check(player.kick.try_kick(), "open-floor kick missed barrel")
	await U.wait(self, 16)
	_check(barrel.visible and barrel._warning.emission_enabled and barrel.global_position.z > start.z + 0.5, "barrel must move clear and show armed pulse")
	await U.wait(self, 60)
	_check(barrel.visible and barrel.damageable.alive, "Open air must not detonate after 0.6 seconds")
	for i in 145:
		await U.wait(self, 1)
		if not barrel.visible:
			break
	_check(not barrel.visible and not Launch.targets(get_tree()).has(barrel), "Strike must detonate once and disable targeting")
	_check(barrel.global_position.z > 8.15 and barrel.global_position.z < 9.0, "Blast missed the real barrier at %s" % barrel.global_position)
	stop.queue_free()
	_check(rec.has_tag(rec.kills, barrel, "barrel_kick"), "missing barrel_kick attribution")
	var blasts := 0
	for hit in rec.hits:
		if hit[0] == witness and hit[1].get("source") == "explosion":
			blasts += 1
			var tags: Array = hit[1]["tags"]
			_check(tags.has("kick") and tags.has("barrel_kick") and tags.has("environment:explosion"), "blast lost attribution")
	_check(blasts == 1, "expected one attributed blast on nearby dummy, got %d" % blasts)
	witness.queue_free()
	await U.wait(self, 170)
	_check(barrel.visible and barrel.damageable.alive and not barrel._warning.emission_enabled and barrel.tags.is_empty(), "respawn must reset flight and tags")
	U.place(player, Vector3(1, 0.1, -5))
	await U.wait(self, 8)
	U.aim(player, barrel.global_position)
	_check(player.lash.try_fire(), "plain lash missed barrel")
	await U.wait(self, 125)
	_check(barrel.visible and barrel.damageable.alive and not barrel._kicked, "plain Q must not arm a barrel")
	barrel.global_position = Vector3(-17, 1.1, 0)
	barrel.linear_velocity = Vector3.ZERO
	barrel.angular_velocity = Vector3.ZERO
	await U.wait(self, 3)
	barrel.apply_hit(10, {})
	player.kick._hit(barrel, Vector3(-17, 3, 0), ["slide_kick"], 25, Vector3.LEFT)
	await U.wait(self, 16)
	_check(barrel.visible, "damaged barrel must still fly before exploding")
	await U.wait(self, 70)
	_check(not barrel.visible, "slide-kicked barrel must explode on the wall on contact")
	barrel.queue_free()

func _budget(room: Node, tun: CombatTuning) -> void:
	await U.seconds(self, 10.0)
	var ds: Array = []
	for i in 6:
		ds.append(room.get_node("Dummy%d" % i))
	for d in ds:
		if d.mode != TargetDummy.Mode.STAND or not d.damageable.alive:
			await U.seconds(self, 3.0)
	for i in ds.size():
		var d: TargetDummy = ds[i]
		d.damageable.take_damage(500.0, {})
		d.launch(Vector3(0, 6, 0), {"tags": ["kick"]})
		await U.wait(self, 4)
	var dead := 0
	for d in ds:
		if d._dead_ragdoll and d._dead_t < tun.dead_fade_after:
			dead += 1
	_check(TargetDummy._dead_ragdolls.size() <= tun.max_dead_ragdolls, "dead ragdoll budget exceeded: %d" % TargetDummy._dead_ragdolls.size())
	await U.seconds(self, tun.dead_fade_after + 3.0)
	for d in ds:
		_check(d.mode == TargetDummy.Mode.STAND and d.damageable.alive, "%s should respawn after fading (mode %d)" % [d.name, d.mode])
