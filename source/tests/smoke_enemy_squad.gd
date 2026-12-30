extends Node
## T3.4x enemy feel + squad (headless, real physics): head-before-body look-at, foot lock/IK, surprise + additive hit reactions +
## limb ragdoll pulse, animation LOD, heavy helmet/armor, shotgunner pellets, rusher telegraphed melee, grenade telegraph + kick back,
## squad suppress/flank/retreat + radio callouts, barrel duck, noise events, player_suppressed.
## godot --headless --path . res://tests/smoke_enemy_squad.tscn --audio-driver Dummy

var fails: Array = []
var arena: EnemyArena
var player: Player
const FACE_PLAYER := PI * 0.5   # rotation.y that faces -X, toward the player at x = -21

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _spawn(pos: Vector3, variant: StringName = &"rifleman", ai := false, cfg: EnemyConfig = null) -> Rifleman:
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	e.variant = variant
	if cfg != null:
		e.config = cfg
	e.ai_enabled = ai
	arena.add_child(e)
	e.global_position = pos
	e.home = pos
	e.rotation.y = FACE_PLAYER
	return e

func _clear() -> void:
	for c in get_tree().get_nodes_in_group(&"enemy"):
		c.queue_free()
	for g in get_tree().get_nodes_in_group(&"enemy_grenade"):
		g.queue_free()
	await _frames(4)
	SquadBoard.reset_all()
	var pd := player.get_node("Damageable") as Damageable
	pd.reset()
	player.global_position = Vector3(-21, 0.1, 15)
	player.velocity = Vector3.ZERO

func _ready() -> void:
	arena = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await _frames(60)
	player = arena.get_node("Player") as Player
	_check(Engine.time_scale == 1.0, "Engine.time_scale must stay 1")
	await _clear()
	await _look_at()
	await _reactions()
	await _lod_and_ik()
	await _helmet_armor()
	await _shotgunner()
	await _rusher()
	await _grenade()
	await _squad()
	await _retreat()
	await _barrel_duck()
	await _noise()
	_check(Engine.time_scale == 1.0, "Engine.time_scale changed")
	if fails.is_empty():
		print("SMOKE ENEMY SQUAD PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE ENEMY SQUAD FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

func _look_at() -> void:
	var e := _spawn(Vector3(-8, 0, 15), &"rifleman", true)
	e.rotation.y = -FACE_PLAYER           # standing with its back to the player
	await _frames(20)
	e.brain.notify_hurt(player.global_position, 1.0)
	var max_head := 0.0
	var lag_ok := false
	var locked := 0
	for i in 40:
		await _frames(1)
		max_head = maxf(max_head, absf(e.look.yaw))
		locked = maxi(locked, e.foot.locked_feet)
		if i == 4 and absf(angle_difference(e.rotation.y, FACE_PLAYER)) > 0.9:
			lag_ok = true
	_check(max_head > 0.5, "head must swing toward the threat first (max head yaw %.2f)" % max_head)
	_check(lag_ok, "body must still be turning 5 frames in (head leads)")
	_check(locked > 0, "feet are pinned while the body turns on the spot")
	await _frames(120)
	_check(absf(angle_difference(e.rotation.y, FACE_PLAYER)) < 0.4, "body ends up facing the threat, err %.2f" % angle_difference(e.rotation.y, FACE_PLAYER))
	_check(e.state_name() != "IDLE", "hurt/alerted enemy leaves IDLE")
	await _clear()

## Out of view the pose is updated only now and then, so give it a moment.
func _swings(e: Rifleman, bone: String) -> bool:
	var at := e.skeleton.find_bone(EnemyRig.P + bone)
	var was := e.skeleton.get_bone_global_pose(at).basis.orthonormalized()
	for i in 40:
		await _frames(1)
		var now := (e.skeleton.global_basis.orthonormalized().inverse() * (e.physical.by_name[bone] as PhysicalBone3D).global_basis.orthonormalized()) if e.physical.simulating \
				else e.skeleton.get_bone_global_pose(at).basis.orthonormalized()
		if Quaternion(now * was.inverse()).get_angle() > 0.12:
			return true
	print("no swing: hits %d mode %d lod %d" % [e.hit_react.hits, e.mode, e.anim_lod()])
	return false

func _reactions() -> void:
	var e := _spawn(Vector3(-8, 0, 15))
	await _frames(30)
	e.look.surprise(1.0)
	await _frames(3)
	_check(e.look.offset(&"torso").length() > 0.01 or e.look.is_active(), "surprise flinch must move the torso/head")
	await _frames(120)
	_check(e.look.offset(&"torso").length() < 0.02, "flinch settles again")
	var arm: Hitbox = null
	for hb in e.hitboxes:
		if String(hb.get_parent().name) == "HitLeftArm":
			arm = hb
	_check(arm != null, "left arm hitbox exists")
	var hp := e.damageable.health
	arm.apply_hit(12.0, {"dir": Vector3(1, 0, 0), "point": arm.global_position})
	_check(await _swings(e, "LeftArm"), "arm hit swings the arm")
	_check(not e.is_launched() and e.damageable.alive, "a shot bends him, it does not count as thrown")
	# Up to 2.5 s when he keeps his feet, up to 7 s when he goes down and gets up again (HIT-2).
	var took := 0
	while took < 900 and (took < 60 or e.hit_react.active() or e.mode != Rifleman.Mode.ALIVE):
		await _frames(1)
		took += 1
	print("arm hit: himself again after %.1f s, falls %d" % [took / 120.0, e.falls + int(e.physical.swayed)])
	_check(not e.hit_react.active() and e.mode == Rifleman.Mode.ALIVE, "the reaction ends and he stands")
	_check(e.damageable.health < hp, "arm hit does damage")
	var head_hb: Hitbox = null
	for hb in e.hitboxes:
		if hb.zone == WeaponDef.Zone.HEAD:
			head_hb = hb
	head_hb.apply_hit(5.0, {"dir": Vector3(0, 0, 1), "point": head_hb.global_position})
	_check(await _swings(e, "Head"), "head hit snaps the head")
	await _clear()

func _lod_and_ik() -> void:
	# ramp under an idle enemy: IK drops the pelvis / moves the feet; flat floor leaves the legs alone
	var flat := _spawn(Vector3(-8, 0, 15))
	await _frames(40)
	var flat_dy := 0.0
	for leg in flat.foot.legs:
		flat_dy = maxf(flat_dy, absf(leg["dy"]))
	_check(flat_dy < 0.03, "flat floor: no foot correction, got %.3f" % flat_dy)
	_check(flat.anim_lod() == 0, "13 m is inside the near LOD")
	flat.config = flat.config.duplicate()
	flat.config.anim_lod_near = 3.0
	_check(flat.anim_lod() == 1, "beyond the near radius the skeleton updates at a lower rate")
	flat.config.anim_lod_far = 5.0
	_check(flat.anim_lod() == 2, "far LOD")
	await _frames(30)
	flat.queue_free()
	var ramp := StaticBody3D.new()
	ramp.collision_layer = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 0.4, 6)
	cs.shape = box
	ramp.add_child(cs)
	arena.add_child(ramp)
	ramp.global_position = Vector3(-14, -0.2, 11)
	ramp.rotation_degrees = Vector3(0, 0, 22)
	var e := _spawn(Vector3(-14, 0.7, 11))
	await _frames(60)
	var dy := 0.0
	for leg in e.foot.legs:
		dy = maxf(dy, absf(leg["dy"]))
	_check(dy > 0.015 or absf(e.foot.pelvis) > 0.01, "slope: IK corrects the planted feet (dy %.3f, pelvis %.3f)" % [dy, e.foot.pelvis])
	_check(e.is_on_floor(), "enemy stands on the ramp")
	ramp.queue_free()
	await _clear()

func _helmet_armor() -> void:
	var e := _spawn(Vector3(-8, 0, 15), &"heavy")
	await _frames(30)
	var lost := [0]
	e.helmet_lost.connect(func(_x): lost[0] += 1)
	_check(e.helmet_on, "heavy wears a helmet")
	var head_hb: Hitbox = null
	var body_hb: Hitbox = null
	for hb in e.hitboxes:
		if hb.zone == WeaponDef.Zone.HEAD:
			head_hb = hb
		elif String(hb.get_parent().name) == "HitSpine2":
			body_hb = hb
	var hp0 := e.damageable.health
	head_hb.apply_hit(60.0, {"dir": Vector3(0, 0, 1), "point": head_hb.global_position})
	var lost_hp := hp0 - e.damageable.health
	_check(absf(lost_hp - 60.0 * e.config.helmet_hit_factor) < 0.01, "first headshot only does %.0f%% (lost %.1f)" % [e.config.helmet_hit_factor * 100.0, lost_hp])
	_check(not e.helmet_on and lost[0] == 1, "headshot knocks the helmet off")
	var loose := 0
	for c in arena.get_children():
		if c is RigidBody3D and not (c is LashableProp):
			loose += 1
	_check(loose >= 1, "the helmet flies off as a physical piece")
	await _frames(10)
	var hp1 := e.damageable.health
	head_hb.apply_hit(40.0, {"dir": Vector3(0, 0, 1), "point": head_hb.global_position})
	_check(absf((hp1 - e.damageable.health) - 40.0) < 0.01, "second headshot hits the bare head in full")
	var hp2 := e.damageable.health
	body_hb.apply_hit(40.0, {"dir": Vector3(0, 0, 1), "point": body_hb.global_position})
	_check(absf((hp2 - e.damageable.health) - 40.0 * (1.0 - e.config.armor)) < 0.01, "armor soaks %.0f%% of body damage" % [e.config.armor * 100.0])
	# a helmet never makes the heavy immortal: lethal damage still kills after the helmet is gone
	e.damageable.take_damage(500.0, {"source": "explosion"})
	_check(e.is_dead(), "explosion damage ignores plates and kills")
	# A helmet reduces damage once. Even a protected hit can exceed remaining health.
	for damage: float in [10.0, 100.0]:
		var heavy := _spawn(Vector3(-8, 0, 12), &"heavy")
		await _frames(5)
		heavy.damageable.health = 5.0
		var head := heavy.skeleton.get_node("HitHead/Hitbox") as Hitbox
		var expected := maxf(0.0, 5.0 - damage * heavy.config.helmet_hit_factor)
		var hit := {"dir": Vector3.BACK, "point": head.global_position}
		var killed := head.apply_hit(damage, hit)
		_check(not heavy.helmet_on and is_equal_approx(heavy.damageable.health, expected), "helmet damage at 5 HP")
		_check(killed == (expected == 0.0) and hit.lethal == killed and heavy.is_dead() == killed, "helmet lethality matches reduced damage")
		if damage == 10.0:
			_check(heavy.damageable.alive, "helmet saves a nearly dead heavy from a light hit")
			_check(head.apply_hit(damage, {"dir": Vector3.BACK, "point": head.global_position}), "second headshot kills")
		else:
			_check(killed, "helmet cannot revive a heavy after lethal damage")
		await _clear()


func _shotgunner() -> void:
	var cfg := (load("res://game/data/enemies/shotgunner.tres") as EnemyConfig).duplicate() as EnemyConfig
	cfg.fire_range = 40.0
	var e := _spawn(Vector3(-12, 0, 15), &"shotgunner", true, cfg)
	var sup := [0]
	var cb := func(a: float): sup[0] += 1
	Events.player_suppressed.connect(cb)
	var rays := [0]
	await _frames(40)
	var tr0 := EnemyFx.count
	await _frames(500)
	Events.player_suppressed.disconnect(cb)
	_check(e.shots_fired > 0, "shotgunner shoots a visible player")
	_check(EnemyFx.count - tr0 >= 3, "a shotgun blast spawns several tracers (%d)" % (EnemyFx.count - tr0))
	_check(e.config.weapon == &"pump", "shotgunner carries the pump")
	await _clear()

func _rusher() -> void:
	var e := _spawn(Vector3(-8, 0, 15), &"rusher", true)
	await _frames(20)
	var wound := false
	var pd := player.get_node("Damageable") as Damageable
	for i in 420:
		await _frames(1)
		if e._melee_t > 0.0:
			wound = true
		if e.melee_strikes > 0:
			break
	_check(wound, "rusher shows a wind-up before stabbing")
	_check(e.melee_strikes >= 1 and pd.health < pd.max_health, "rusher lands a stab on a player who stands still")
	_check(e.shots_fired == 0, "rusher has no firearm")
	_check(e.config.run_speed > 6.0, "rusher is fast")
	await _clear()
	# whiff: the player leaves arm's length during the wind-up
	var e2 := _spawn(Vector3(-8, 0, 15), &"rusher", true)
	e2.brain.last_known = player.global_position
	await _frames(10)
	for i in 400:
		await _frames(1)
		if e2._melee_t > 0.0:
			player.global_position += Vector3(0, 0, -4.0)   # dash sideways out of range
			break
	var hp := (player.get_node("Damageable") as Damageable).health
	await _frames(60)
	_check((player.get_node("Damageable") as Damageable).health >= hp, "stepping away during the wind-up avoids the stab")
	await _clear()

func _grenade() -> void:
	var cfg := (load("res://game/data/enemies/rifleman_b.tres") as EnemyConfig).duplicate() as EnemyConfig
	cfg.grenade_cooldown = 3.0
	cfg.grenade_min_range = 3.0
	cfg.grenade_windup = 0.4
	cfg.grenade_fuse = 2.0
	player.global_position = Vector3(-21, 0.1, 0)   # behind the rack
	var e := _spawn(Vector3(-15, 0, 0), &"rifleman", true, cfg)
	e.brain.state = EnemyBrain.State.ENGAGE
	e.brain.since_seen = 1.0
	e.brain.last_known = player.global_position
	e.board.grenade_cd = 0.0
	var thrown: Array = []
	e.grenade_thrown.connect(func(_who, g): thrown.append(g))
	var telegraphed := false
	for i in 400:
		await _frames(1)
		if e._throw_t > 0.0:
			telegraphed = true
		if not thrown.is_empty():
			break
	_check(telegraphed, "the throw is telegraphed (wind-up visible)")
	_check(not thrown.is_empty(), "grenadier lobs a grenade at the hiding player")
	var said := false
	for c in e.board.call_log:
		if c["kind"] == &"grenade":
			said = true
	_check(said, "grenade radio call is logged")
	if not thrown.is_empty():
		var g: EnemyGrenade = thrown[0]
		_check(g.is_in_group(&"lashable"), "grenade can be kicked or lashed")
		Launch.launch(g, Vector3(10, 4, 0), {"tags": ["kick"]})
		_check(g.thrown_back(), "a kicked grenade is marked as thrown back")
		var boom := [0]
		g.exploded.connect(func(_p): boom[0] += 1)
		# The fuse burns in the grenade's own time, and a kick slows that down for a moment.
		var burnt := 0
		var slowest := 1.0
		while boom[0] == 0 and burnt < 900 and is_instance_valid(g):
			slowest = minf(slowest, g.local_time.scale)
			await _frames(1)
			burnt += 1
		print("grenade: %d ticks after the kick, slowest own time %.2f" % [burnt, slowest])
		_check(boom[0] == 1, "grenade explodes after its fuse (%d ticks, still there %s)" % [burnt, is_instance_valid(g)])
		await _frames(5)
	await _clear()

func _squad() -> void:
	# The checks below need a living target. A squad with good angles can kill a motionless player in this time.
	var pd := player.get_node("Damageable") as Damageable
	pd.max_health = 10000.0
	pd.reset()
	var sup := [0]
	var cb := func(a: float): sup[0] += 1
	Events.player_suppressed.connect(cb)
	var cfg := (load("res://game/data/enemies/rifleman.tres") as EnemyConfig).duplicate() as EnemyConfig
	cfg.spread_start_deg = 6.0
	cfg.accuracy = 0.2
	cfg.aggression = 0.7
	var squad: Array[Rifleman] = []
	for z in [11.0, 15.0, 19.0]:
		squad.append(_spawn(Vector3(-8, 0, z), &"rifleman", true, cfg))
	var board := squad[0].board
	await _frames(30)
	var saw_sup := false
	var saw_flank_order := false
	var flanked := false
	for i in 900:
		await _frames(1)
		for e in squad:
			if e.order == SquadBoard.Order.SUPPRESS:
				saw_sup = true
			if e.order == SquadBoard.Order.FLANK:
				saw_flank_order = true
			if e.brain.state == EnemyBrain.State.FLANK:
				flanked = true
		if saw_sup and flanked and sup[0] > 0:
			break
	Events.player_suppressed.disconnect(cb)
	_check(squad[1].board == squad[0].board, "enemies in one room share one blackboard")
	_check(board.has_contact(), "blackboard knows the last contact")
	_check(saw_sup and saw_flank_order, "one suppresses while one flanks (sup %s flank %s)" % [saw_sup, saw_flank_order])
	_check(flanked, "the flanker actually moves around (player took %.0f)" % (10000.0 - pd.health))
	var kinds := {}
	for c in board.call_log:
		kinds[c["kind"]] = true
	_check(kinds.has(&"contact"), "contact callout logged, got %s" % [kinds.keys()])
	_check(sup[0] > 0, "near misses emit player_suppressed")
	await _clear()

func _retreat() -> void:
	var squad: Array[Rifleman] = []
	for z in [10.0, 12.5, 15.0, 17.5, 20.0]:
		squad.append(_spawn(Vector3(-8, 0, z), &"rifleman", true))
	await _frames(90)
	for i in 4:
		squad[i].damageable.take_damage(1000.0, {})
	var last := squad[4]
	var retreated := false
	for i in 200:
		await _frames(1)
		if last.order == SquadBoard.Order.RETREAT:
			retreated = true
			break
	_check(retreated, "a squad under 40 percent pulls back (strength %.2f)" % last.board.strength())
	await _frames(20)
	_check(last.state_name() == "COVER" or last.brain.state == EnemyBrain.State.COVER, "retreating enemy runs for cover, state %s" % last.state_name())
	var kinds := {}
	for c in last.board.call_log:
		kinds[c["kind"]] = true
	_check(kinds.has(&"man_down") or kinds.has(&"retreat"), "losses are called out, got %s" % [kinds.keys()])
	await _clear()

func _barrel_duck() -> void:
	var e := _spawn(Vector3(-8, 0, 15), &"rifleman", true)
	e.brain.last_known = player.global_position
	e.brain.state = EnemyBrain.State.ENGAGE
	await _frames(20)
	var prop := LashableProp.new()
	arena.add_child(prop)
	prop.global_position = Vector3(2, 1.0, 15)
	await _frames(2)
	prop.launch(Vector3(-16, 1.0, 0), {"tags": ["kick"]})
	var ducked := false
	for i in 40:
		await _frames(1)
		if e.brain.ducking or e._dodge_t > 0.0:
			ducked = true
			break
	_check(ducked, "enemy ducks when a barrel-sized prop flies at it")
	prop.queue_free()
	await _clear()

func _noise() -> void:
	var e := _spawn(Vector3(20, 0, -2), &"rifleman", true)
	await _frames(20)
	_check(e.state_name() == "IDLE", "idle before the noise")
	Events.noise_made.emit(Vector3(10, 1, -2), 6.0)
	await _frames(3)
	_check(e.state_name() == "IDLE", "a quiet noise out of range is ignored")
	Events.noise_made.emit(Vector3(10, 1, -2), 30.0)
	await _frames(3)
	_check(e.state_name() == "SEARCH", "breaking glass sends it to investigate, state %s" % e.state_name())
	_check(absf(e.brain.last_known.x - 10.0) < 0.1, "it heads for the noise")
	await _clear()
