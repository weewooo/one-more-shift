extends Node
## Rifleman in the enemy arena (headless, real physics): spawn + animate, headshot kill, body damage, launch -> ragdoll -> getup,
## death ragdoll cleanup, shoots when it sees the player and not through walls.
## godot --headless --path . res://tests/smoke_enemy.tscn

var fails: Array = []
var arena: EnemyArena
var player: Player

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _spawn(pos: Vector3, ai := false, cfg: EnemyConfig = null) -> Rifleman:
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	if cfg != null:
		e.config = cfg
	e.ai_enabled = ai
	arena.add_child(e)
	e.global_position = pos
	e.home = pos
	return e

func _ready() -> void:
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await _frames(60)
	player = arena.get_node("Player") as Player
	_check(Engine.time_scale == 1.0, "Engine.time_scale must stay 1")
	await _spawn_and_hits()
	await _launch_getup()
	await _death_ragdoll()
	await _shooting()
	await _wall_block()
	await _nav_test()
	_check(Engine.time_scale == 1.0, "Engine.time_scale changed")
	if fails.is_empty():
		print("SMOKE ENEMY PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE ENEMY FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

func _hitbox(e: Rifleman, head: bool) -> Hitbox:
	for hb in e.hitboxes:
		if (hb.zone == WeaponDef.Zone.HEAD) == head:
			return hb
	return null

func _spawn_and_hits() -> void:
	var e := _spawn(Vector3(10, 0, 18))
	await _frames(30)
	_check(e.state_name() == "IDLE", "rifleman idle after spawn, got %s" % e.state_name())
	_check(e.hitboxes.size() >= 10 and _hitbox(e, true) != null, "hitboxes (head + body) must exist")
	_check(e.is_in_group(&"launchable") and e.is_in_group(&"enemy"), "groups")
	_check(_hitbox(e, true).is_in_group(&"aim_target"), "hitbox in aim_target")
	var before := e.skeleton.get_bone_pose(e.skeleton.find_bone("mixamorig_Spine")).basis
	await _frames(40)
	e.anim.set_locomotion(Vector3(0, 0, -4.6), true, 0.5)
	await _frames(40)
	var after := e.skeleton.get_bone_pose(e.skeleton.find_bone("mixamorig_Spine")).basis
	_check(not before.is_equal_approx(after), "skeleton must animate")
	# body shots
	var rec_tags: Array = []
	var cb := func(_t, info): rec_tags.append(info.get("zone", -1))
	Events.hit.connect(cb)
	_hitbox(e, false).apply_hit(55.0, {"dir": Vector3(0, 0, -1)})
	_check(absf(e.damageable.health - 45.0) < 0.01, "55 body damage -> 45 hp, got %s" % e.damageable.health)
	_check(e.damageable.alive, "alive after one body shot")
	Events.hit.disconnect(cb)
	await _frames(20)
	_hitbox(e, true).apply_hit(137.5, {"dir": Vector3(0, 0, -1)})
	_check(not e.damageable.alive and e.is_dead(), "headshot must kill")
	_check(e.state_name() == "DYING", "standing kill plays a death clip, got %s" % e.state_name())
	var e2 := _spawn(Vector3(14, 0, 18))
	await _frames(20)
	_hitbox(e2, true).apply_hit(137.5, {"dir": Vector3(0, 0, -1)})
	_check(e2.is_dead(), "revolver headshot (55 x 2.5) kills a fresh rifleman")
	e.queue_free()
	e2.queue_free()

func _launch_getup() -> void:
	var e := _spawn(Vector3(10, 0, 5))
	await _frames(30)
	var tags: Array = []
	var cb := func(_t, info): tags.append_array(info.get("tags", []))
	Events.hit.connect(cb)
	e.launch(Vector3(0, 6, -14), {"tags": ["kick"]})
	_check(e.is_launched() and e.state_name() == "RAGDOLL", "launch -> ragdoll")
	await _frames(100)
	_check(e.physical.simulating, "physical bones simulating")
	e.suspend(1.0)
	await _frames(20)
	_check(e.is_suspended() and absf(e.local_time.scale - 0.2) < 0.05, "suspend: local time %.2f" % e.local_time.scale)
	var got_up := false
	var saw_getup := false
	for i in 12:
		await _frames(120)
		if e.mode == Rifleman.Mode.GETUP:
			saw_getup = true
		if e.mode == Rifleman.Mode.ALIVE:
			got_up = true
			break
	Events.hit.disconnect(cb)
	_check(saw_getup and got_up, "alive launched enemy must settle and get up (mode %s)" % e.state_name())
	_check(e.damageable.alive and not e.physical.simulating, "alive and not simulating after getup")
	_check(e.hitboxes[0].collision_layer == 2, "hitboxes still on layer 2")
	e.queue_free()

func _death_ragdoll() -> void:
	var cfg := (load("res://game/data/enemies/rifleman.tres") as EnemyConfig).duplicate() as EnemyConfig
	cfg.corpse_time = 1.0
	cfg.corpse_fade = 0.5
	var e := _spawn(Vector3(10, 0, 5), false, cfg)
	await _frames(30)
	var tags: Array = []
	var cb := func(_t, info): tags.append_array(info.get("tags", []))
	Events.killed.connect(cb)
	e.launch(Vector3(0, 6, 10), {"tags": ["lash"]})
	await _frames(20)
	_hitbox(e, false).apply_hit(500.0, {"dir": Vector3(0, 0, 1)})
	_check(e.is_dead() and e.physical.simulating, "killed while launched stays a ragdoll")
	_check(tags.has("lash"), "killed tags carry the launch tag, got %s" % [tags])
	Events.killed.disconnect(cb)
	await _frames(400)
	_check(not is_instance_valid(e) or e.is_queued_for_deletion(), "corpse freed after fade")
	# many corpses: budget
	for i in 9:
		var c := _spawn(Vector3(-4 + i, 0, 10))
		await _frames(2)
		c.launch(Vector3(0, 2, 0), {})
		await _frames(2)
		c.damageable.take_damage(1000.0, {})
	await _frames(5)
	var live := 0
	for c in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(c) and c._fade < 0.0 and c.is_dead():
			live += 1
	_check(live <= 6, "corpse budget exceeded: %d" % live)
	for c in get_tree().get_nodes_in_group(&"enemy"):
		c.queue_free()
	await _frames(5)

func _shooting() -> void:
	player.global_position = Vector3(-21, 0.1, 15)
	player.velocity = Vector3.ZERO
	var pd := player.get_node("Damageable") as Damageable
	var cfg := (load("res://game/data/enemies/rifleman.tres") as EnemyConfig).duplicate() as EnemyConfig
	cfg.accuracy = 1.0
	cfg.spread_start_deg = 1.0
	cfg.spread_min_deg = 0.5
	var e := _spawn(Vector3(-8, 0, 15), true, cfg)
	e.rotation.y = PI * 0.5   # face -X toward the player
	await _frames(60)
	var spotted := [0]
	e.spotted.connect(func(_x): spotted[0] += 1)
	var tr0 := EnemyFx.count
	await _frames(600)
	_check(e.state_name() != "IDLE", "rifleman must notice a player in plain view, state %s" % e.state_name())
	_check(e.shots_fired > 0, "must shoot a visible player")
	_check(EnemyFx.count > tr0, "tracers must be spawned")
	_check(pd.health < pd.max_health, "visible player must take damage (hp %s)" % pd.health)
	e.queue_free()
	await _frames(5)

func _wall_block() -> void:
	var pd := player.get_node("Damageable") as Damageable
	pd.reset()
	player.global_position = Vector3(-21, 0.1, 0)
	player.velocity = Vector3.ZERO
	var e := _spawn(Vector3(-15, 0, 0), true)
	e.rotation.y = PI * 0.5   # facing -X, the rack is in between
	e.patrol_radius = 0.1
	await _frames(500)
	_check(not e.sees_player, "no sight through the rack")
	_check(e.shots_fired == 0, "must not shoot through a wall (%d shots)" % e.shots_fired)
	_check(pd.health >= pd.max_health, "player must be unhurt behind the wall")
	e.queue_free()

func _nav_test() -> void:
	player.global_position = Vector3(-21, 0.1, 15)
	var pd := player.get_node("Damageable") as Damageable
	pd.reset()
	var e := _spawn(Vector3(20, 0, -2), true)
	e.brain.last_known = Vector3(-10, 0, 14)
	e.brain.state = EnemyBrain.State.SEARCH
	e.brain.state_timer = 30.0
	var start := e.global_position
	await _frames(900)
	_check(start.distance_to(e.global_position) > 8.0, "enemy must navigate toward the last known position (moved %.1f m)" % start.distance_to(e.global_position))
	_check(absf(e.global_position.x) < 26.0 and absf(e.global_position.z) < 21.0 and e.global_position.y > -1.0, "enemy stays inside the arena")
	e.queue_free()
