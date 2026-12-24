extends Node
## Enemy reactions in the arena (headless, real physics): bullets make the living reel without moving them, a shove stumbles,
## killed enemies drop their weapon as a falling prop (freed with the corpse), a near miss from the view camera suppresses,
## the marksman shows its laser and shoots, a rusher sidesteps when aimed at.
## godot --headless --path . res://tests/smoke_enemy_react.tscn

var fails: Array = []
var arena: EnemyArena
var player: Player

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _secs(t: float) -> void:
	await _frames(int(t * Engine.physics_ticks_per_second) + 2)

func _spawn(pos: Vector3, ai := false, variant := &"rifleman") -> Rifleman:
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	e.variant = variant
	e.ai_enabled = ai
	arena.add_child(e)
	e.global_position = pos
	e.home = pos
	return e

func _hitbox(e: Rifleman, head: bool, part := "") -> Hitbox:
	for hb in e.hitboxes:
		if part != "" and not String(hb.get_parent().name).contains(part):
			continue
		if (hb.zone == WeaponDef.Zone.HEAD) == head:
			return hb
	return null

func _ready() -> void:
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await _frames(60)
	player = arena.get_node("Player") as Player
	player.global_position = Vector3(-21, 0.1, -12)
	fails.append_array(preload("res://tests/test_wound_reaction.gd").new().run_rig(arena))
	await _stagger()
	await _active()
	await _knee()
	await _weapon_drop()
	await _knockdown()
	await _near_miss()
	await _marksman()
	await _rusher_evade()
	_check(Engine.time_scale == 1.0, "Engine.time_scale changed")
	if fails.is_empty():
		print("SMOKE ENEMY REACT PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE ENEMY REACT FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

## A heavy beating stops his fire for a moment. It never moves him (owner, 2026-12-23), so there is no stumble along the shot any more.
func _stagger() -> void:
	var e := _spawn(Vector3(10, 0, 18))
	await _frames(40)
	var p0 := e.global_position
	var hb := _hitbox(e, false, "Spine")
	_check(hb != null, "spine hitbox")
	hb.apply_hit(50.0, {"dir": Vector3(1, 0, 0), "point": hb.global_position})
	_check(e.react.staggered() and e.react.shot and e.hit_react.active(), "50 torso dmg must make him reel")
	await _frames(60)
	_check((e.global_position - p0).slide(Vector3.UP).length() < 0.01, "a bullet never moves a living man (moved %s)" % (e.global_position - p0))
	_check(e.mode == Rifleman.Mode.ALIVE and e.shots_fired == 0, "stays on his feet")
	await _frames(30)
	_check(not e.react.staggered(), "stagger ends")
	e.queue_free()
	await _frames(5)

## Active ragdoll: a shove that is no bullet (boot, charge) is a physical stumble that keeps him alive and on this side of "launched".
func _active() -> void:
	var e := _spawn(Vector3(10, 0, 18))
	# Out of view the cheap stagger does. Look at him.
	player.get_node("CameraRig").set("yaw", atan2(player.global_position.x - 10.0, player.global_position.z - 18.0))
	e.config.sturdiness = 1.0
	await _frames(40)
	e._stumble(Vector3.RIGHT, 0.5, "Spine2")
	await _frames(4)
	_check(e.stumbles == 1 and e.physical.soft and e.mode == Rifleman.Mode.RAGDOLL, "hard shove hands the body to physics")
	_check(not e.is_launched(), "a stumbling man is not airborne prey")
	await _frames(300)
	_check(e.mode == Rifleman.Mode.ALIVE and not e.physical.simulating, "sturdy man is back on his feet, mode %d" % e.mode)
	e.config.sturdiness = 0.0
	e._stumble(Vector3.RIGHT, 0.95, "Spine2")      # hard enough whatever his luck
	await _frames(170)
	_check(e.falls == 1 and e.physical.hips_pos().y - e.global_position.y < 0.6, "weak man goes down")
	e.launch(Vector3(0, 6, -12), {"tags": ["kick"]})
	_check(e.is_launched() and not e.physical.soft, "a kick on the way down is a real launch")
	await _frames(900)
	_check(e.mode == Rifleman.Mode.ALIVE, "gets up again, mode %d" % e.mode)
	e.queue_free()
	await _frames(5)

## A shot leg buckles under him and catches itself, he does not kneel down for a second.
func _knee() -> void:
	var e := _spawn(Vector3(10, 0, 10))
	await _frames(40)
	var hb := _hitbox(e, false, "Leg")
	_check(hb != null, "leg hitbox")
	if hb == null:
		return
	var hips := e.skeleton.find_bone(EnemyRig.P + "Hips")
	var tall := e.skeleton.get_bone_global_pose(hips).origin.y
	var least := tall
	hb.apply_hit(35.0, {"dir": Vector3(0, 0, 1), "point": hb.global_position})
	for i in 60:
		await _frames(1)
		least = minf(least, e.skeleton.get_bone_global_pose(hips).origin.y)
	_check(least < tall - 0.04, "the leg gives way (hips %.3f -> %.3f)" % [tall, least])
	await _frames(240)
	_check(e.anim.current_state() == "combat" and not e.hit_react.active(), "stands again, got %s" % e.anim.current_state())
	e.queue_free()
	await _frames(5)

func _weapon_drop() -> void:
	var e := _spawn(Vector3(6, 0, 18))
	await _frames(40)
	_hitbox(e, true).apply_hit(999.0, {"dir": Vector3(0, 0, -1)})
	_check(e.has_dropped_weapon(), "dead enemy drops its weapon")
	var drop := e._drop
	var y0 := drop.global_position.y
	await _frames(90)
	_check(is_instance_valid(drop) and drop.global_position.y < y0 - 0.3, "dropped weapon falls (y %.2f -> %.2f)" % [y0, drop.global_position.y if is_instance_valid(drop) else -1.0])
	_check(drop.global_position.y > -1.0, "dropped weapon lands on the floor, not through it")
	e._dead_t = e.config.corpse_time
	await _secs(e.config.corpse_fade + 0.4)
	_check(not is_instance_valid(drop), "dropped weapon freed with the corpse")

func _near_miss() -> void:
	var e := _spawn(Vector3(0, 0, 18), true)
	await _frames(30)
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = Vector3(0, 1.5, 0)
	var chest := e.global_position + Vector3(0, 1.3, 0)
	cam.look_at(chest + Vector3(0.7, 0, 0))
	cam.make_current()
	await _frames(2)
	Events.shot_fired.emit(null)
	await _frames(3)
	_check(e.react.near_misses == 1 and e.react.suppression > 0.1, "near miss must suppress (%d, %.2f)" % [e.react.near_misses, e.react.suppression])
	cam.look_at(chest)
	await _frames(1)
	_check(e.player_aiming_at_me(), "aim on chest detected")
	cam.look_at(chest + Vector3(4, 0, 0))
	await _frames(1)
	Events.shot_fired.emit(null)
	await _frames(3)
	_check(e.react.near_misses == 1, "a wide shot is no near miss")
	cam.queue_free()
	e.queue_free()
	await _frames(5)

func _marksman() -> void:
	player.global_position = Vector3(-21, 0.1, 15)
	player.velocity = Vector3.ZERO
	var pd := player.get_node("Damageable") as Damageable
	pd.reset()
	var e := _spawn(Vector3(-2, 0, 15), true, &"marksman")
	e.rotation.y = PI * 0.5
	await _frames(30)
	_check(e.config.display_name == "Marksman" and e._laser != null, "marksman variant with laser")
	var lit := false
	var worst := [0.0]
	e.shot.connect(func(en, _f, _t): worst[0] = maxf(worst[0], en.aim_error_deg))
	for i in 600:
		await get_tree().physics_frame
		if e._laser != null and e._laser.visible:
			lit = true
		if lit and e.shots_fired > 0:
			break
	_check(lit, "marksman laser must show while it aims")
	_check(worst[0] < 5.0, "weapon must point at the player when it fires (worst %.1f deg)" % worst[0])
	_check(e.shots_fired > 0, "marksman must shoot a visible player")
	_check(pd.health > 0.0 and pd.health >= pd.max_health - e.config.damage * e.shots_fired - 0.01, "marksman shot is never a one-shot")
	e.queue_free()
	await _frames(5)
	pd.reset()

func _rusher_evade() -> void:
	player.global_position = Vector3(-21, 0.1, 15)
	var e := _spawn(Vector3(-6, 0, 15), true, &"rusher")
	e.rotation.y = PI * 0.5
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var dodged := false
	for i in 240:
		cam.global_position = player.global_position + Vector3(0, 1.5, 0)
		var chest := e.global_position + Vector3(0, 1.25, 0)
		if cam.global_position.distance_to(chest) > 0.5:
			cam.look_at(chest)
		await get_tree().physics_frame
		if e._dodge_t > 0.0:
			dodged = true
			break
	_check(dodged, "rusher must sidestep when aimed at")
	cam.queue_free()
	e.queue_free()
	await _frames(5)

## Point-blank pump into a living man: no flight any more. He loses his balance, goes down close to where he stood and gets up again.
func _knockdown() -> void:
	var e := _spawn(Vector3(6, 0, 18))      # the player is far away, or he would step back in surprise by himself
	await _frames(40)
	var p0 := e.global_position
	var hb := _hitbox(e, false, "Spine")
	hb.apply_hit(60.0, {"weapon": load("res://game/data/weapons/pump.tres"), "pellet_hits": 8, "dir": Vector3(1, 0, 0), "point": hb.global_position})
	var out := 0.0
	for i in 1000:
		await _frames(1)
		out = maxf(out, (e.global_position - p0).slide(Vector3.UP).length())
	_check(e.falls == 1 and e.mode == Rifleman.Mode.ALIVE and out < 2.0, "a pump takes him down and he gets up (%s, falls %d, %.2f m)" % [e.state_name(), e.falls, out])
	e.queue_free()
	await _frames(5)
