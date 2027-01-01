extends Node
## Solo side of the zombie match: the real player, WeaponHolder and Rifleman zombies behind the `crew` interface of
## survival_match.gd. ArenaRun creates it and keeps the counters the HUD, bot and summary read.
const Match := preload("res://game/modes/survival_match.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
const Maps := preload("res://game/modes/survival_maps.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const Special := preload("res://game/modes/survival_special.gd")
const Shock := preload("res://game/modes/survival_shock.gd")
const Difficulty := preload("res://game/settings/difficulty.gd")

var run: Node
var game: Match
var map: Node3D
var player: Node3D
var boss: Rifleman
var shock: Node
var _motion: MovementTuning
var _busy := {}              ## unit id -> seconds away from its feet
var _last_hit := {}          ## unit id -> physics frame, one hit award per shot
var _count := 0
var _down_left := 0.0
var _units: Array = []
var _units_at := -Vector2i.ONE   ## physics and rendered frame of the list

func start(run_: Node, player_: Node3D, seed_value: int, wave: int) -> bool:
	run = run_
	player = player_
	map = Maps.create(get_tree())
	if map == null:
		return false
	run.arena.add_child(map)
	if map.has_method(&"build_dynamic"):
		map.build_dynamic()
	_motion = grounded(player.locomotion.tuning)
	player.locomotion.tuning = _motion
	player.locomotion.air_jumps_left = 0
	game = Match.new()
	game.name = "ZombieMatch"
	game.density = Difficulty.scale(get_tree(), &"density")
	run.arena.add_child(game)
	game.setup(self, map, seed_value, wave)
	FallGuard.add_clip_box(run.arena, map.bounds.grow(0.5))
	EnemyKit.prepare_infected(run.arena, 38)      # 24 alive, 6 maimed, 6 corpses, 2 spare
	EnemyKit.prepare(run.arena, Rules.TYRANT.model_path, 6)      # Tyrant, bloaters and screamers share this rig
	_place()
	run.mods.regen_enabled = true
	run.mods.regen_rate_mult = Rules.TUNE.health_regen
	run.mods.ammo_drop_mult = 0.0
	run.mods.health_drop_mult = 0.0
	apply_perks(run.mods, [])
	CombatRules.use(self, Rules.combat())
	# Own copy for this match. The other modes keep their kick.
	var boots: CombatTuning = (player.kick._t() as CombatTuning).duplicate()
	boots.kick_cooldown = Rules.TUNE.kick_pause
	boots.kick_damage = Rules.TUNE.kick_damage
	player.kick.tuning = boots
	player.grenade.supply = func(take: bool) -> bool: return game.has_grenade(0, take)
	player.grenade.prepare = _arm
	game.round_began.connect(_round_began)
	game.round_cleared.connect(func(_n: int) -> void: game.cue(&"clear", player.global_position))
	var ev := get_node("/root/Events")
	ev.hit.connect(_on_hit)
	ev.killed.connect(_on_killed)
	# One purse with a fixed price list. Style awards belong to Push, here they paid for half a build on the side.
	ev.killed.disconnect(player.skillshots._on_killed)
	player.health.damageable.damaged.connect(_on_player_damaged)
	Sfx.survival_cue(player, player.global_position, &"opening")
	return true

## The numbers of this mode for a thrown grenade. Where it goes off decides whether gas burns.
func _arm(shell: Node) -> void:
	Rules.arm_grenade(shell)
	shell.finished.connect(func() -> void:
		if shell.remaining <= 0.0:
			_blasted(shell.global_position))

func _blasted(at: Vector3) -> void:
	game.events.ignite(0, at)

func _place() -> void:
	var spots: Array = map.layout().spawns
	var at: Vector3 = map.to_global(spots[0]) + Vector3.UP * 0.1
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var guard := run.arena.get_node_or_null("FallGuard") as FallGuard
	if guard:
		guard.enter_room(map.bounds, at)
	# Look at the nearest station so the first seconds explain themselves.
	var best := INF
	var look := Vector3.FORWARD
	for s in game.stations:
		if s.kind == &"gun" and at.distance_to(s.at) < best:
			best = at.distance_to(s.at)
			look = s.at - at
	var rig: Node3D = player.camera_rig
	rig.yaw = atan2(-look.x, -look.z)
	rig.pitch = 0.0
	rig.global_rotation = Vector3(0, rig.yaw, 0)

func _physics_process(dt: float) -> void:
	if game == null or not is_instance_valid(player):
		return
	for unit in units():
		var id: int = unit.get_instance_id()
		_busy[id] = float(_busy.get(id, 0.0)) + dt if unit.mode != Rifleman.Mode.ALIVE else 0.0
	game.tick(dt)
	var cmd := InputSource.cmd_of(player)
	if player.dead or not cmd.live or player.weapon_holder.pickup_candidate() != null:
		game.release(0)
	else:
		game.use(0, eye(0), aim(0), cmd.held(InputCmd.B.PICKUP), cmd.pressed(InputCmd.B.PICKUP), dt)
	game.hurry(0, cmd.live and not player.dead and cmd.held(InputCmd.B.GRAPPLE), dt)
	run.mods.update_reload(player.locomotion.is_sliding())
	run.mods.damage_mult = 60.0 if game.one_hit_left > 0.0 else 1.0
	_drive_zombies()
	_sync_run()

## Zombies always know where the living are. The brain keeps its senses for reactions only.
func _drive_zombies() -> void:
	var list := units()
	if Engine.get_physics_frames() % 30 == 0:
		# Full animation costs more than twice the reduced one. Only the closest few need it, a crowd hides the rest.
		var at := player.global_position
		var ranked := list.duplicate()
		ranked.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
		for i in ranked.size():
			ranked[i].config.anim_lod_near = 9.0 if i < Rules.TUNE.detailed_zombies else 0.0
	for e: Rifleman in list:
		if e.mode != Rifleman.Mode.ALIVE or not e.ai_enabled:
			continue
		if game.down[0]:
			e.brain.state = EnemyBrain.State.IDLE
			e.brain.aware = false
			continue
		if e.brain.state in [EnemyBrain.State.IDLE, EnemyBrain.State.SEARCH]:
			e.brain.notify_hurt(player.global_position, 1.0)   # never while ALERT, that would restart its reaction
		e.brain.last_known = player.global_position
		e.brain.since_seen = minf(e.brain.since_seen, 1.0)

func _sync_run() -> void:
	run.wave = game.wave
	run.points = game.points[0]
	run.kills = game.kills
	run._quota = game.quota
	run._alive = units().size()
	run._break_left = game.rest_left
	run._boss = boss if is_instance_valid(boss) and not boss.is_dead() else null
	run.state = run.State.OVER if game.phase == Match.Phase.OVER else (run.State.TRANSITION if game.phase == Match.Phase.REST else run.State.FIGHT)

func _round_began(number: int) -> void:
	_last_hit.clear()
	_busy.clear()
	Sfx.survival_cue(player, player.global_position, &"elite_wave" if Rules.boss(number) else &"wave")
	get_tree().set_meta(run.META, {"seed": run.seed_, "wave": number})
	run.wave_started.emit(number, run.room_id)

# ---- crew: player ---------------------------------------------------------------------------------------------------
func seats() -> int:
	return 1

func body(_i: int) -> Node3D:
	return player if is_instance_valid(player) else null

func active(_i: int) -> bool:
	return is_instance_valid(player) and not player.dead and not game.down[0]

func eye(_i: int) -> Vector3:
	return player.global_position + Vector3.UP * player.locomotion.eye_height

func aim(_i: int) -> Vector3:
	return -Basis.from_euler(Vector3(player.camera_rig.pitch, player.camera_rig.yaw, 0.0)).z

func current(_i: int) -> WeaponDef:
	return player.weapon_holder.current_def()

func _state_of(id: StringName) -> WeaponState:
	for s: WeaponState in player.weapon_holder.states:
		if s.def.id == id:
			return s
	return null

func tier_of(_i: int, id: StringName) -> int:
	var s := _state_of(id)
	return Kiln.tier(s.def) if s != null else -1

func needs_ammo(_i: int, id: StringName) -> bool:
	var s := _state_of(id)
	return s != null and (s.reserve < s.def.reserve_max or s.mag < s.mag_cap())

func give(_i: int, id: StringName) -> void:
	player.weapon_holder.survival_buy(Kiln.stock(id))

func refill(_i: int, id: StringName) -> void:
	var s := _state_of(id)
	if s != null:
		s.reserve = s.def.reserve_max
		s.mag = maxi(s.mag, s.mag_cap()) if not s.reloading else s.mag
		player.weapon_holder._publish_ammo()

func refill_all() -> void:
	player.weapon_holder.grant_max_ammo()

func upgrade(_i: int, tier: int) -> bool:
	var offer: Dictionary = player.weapon_holder.survival_upgrade_quote()
	return not offer.is_empty() and int(offer.tier) == tier and player.weapon_holder.survival_upgrade()

func perks_changed(i: int) -> void:
	apply_perks(run.mods, game.perks[i])
	var t := motion_for(_motion, game.perks[i])
	if game.down[i]:
		t = t.duplicate()
		for key in ["walk_speed", "sprint_speed", "crouch_speed"]:
			t.set(key, 1.6)
		t.jump_velocity = 0.0
		t.stand_eye = 0.75
	player.locomotion.tuning = t
	player.kick.tuning.kick_cooldown = Rules.kick_pause(game.perks[i])
	var hp: Damageable = player.health.damageable
	hp.max_health = player.health.tuning.max_health + run.mods.max_health_bonus
	hp.health = hp.max_health if game.has_perk(i, &"bulwark") and not game.down[i] else minf(hp.health, hp.max_health)
	player.health._publish()

## Shared with co-op, so a perk means the same in both modes.
static func apply_perks(mods: RunModifiers, owned: Array) -> void:
	var t: Resource = Rules.TUNE
	mods.max_health_bonus = t.health_bonus if owned.has(&"bulwark") else 0.0
	mods.base_reload_speed = t.reload_speed if owned.has(&"quickload") else 1.0
	mods.fire_rate_mult = t.fire_rate if owned.has(&"rapid") else 1.0
	mods.kick_distance_mult = t.kick_bonus if owned.has(&"longhaul") else 1.0
	mods.kick_force_mult = mods.kick_distance_mult
	mods.update_reload(false)

## No double jump in this mode (owner, 2026-12-30): one jump over the whole pack was too strong. The other modes keep theirs.
static func grounded(base: MovementTuning) -> MovementTuning:
	var t := base.duplicate() as MovementTuning
	t.air_jumps = 0
	return t

static func motion_for(base: MovementTuning, owned: Array) -> MovementTuning:
	if not owned.has(&"longhaul"):
		return base
	var t := base.duplicate() as MovementTuning
	t.walk_speed *= Rules.TUNE.move_speed
	t.sprint_speed *= Rules.TUNE.move_speed
	t.slide_boost_max_speed *= Rules.TUNE.move_speed
	return t

func hurt(_i: int, amount: float, at: Vector3) -> void:
	player.health.damageable.take_damage(amount, {"source": "hazard", "point": at})

## The `damaged` signal runs before Damageable decides about death: the last chance to go down instead.
func _on_player_damaged(_amount: float, _info: Dictionary) -> void:
	var hp: Damageable = player.health.damageable
	if game.down[0]:
		hp.health = maxf(hp.health, 1.0)
		return
	if hp.health > 0.0:
		return
	if game.fell(0):
		hp.health = 1.0
		player.reset_traversal()
		run.mods.damage_taken_mult = 0.0
		game.announce("DOWN   /   SECOND WIND CARRIES YOU", &"warn")
		_shove()

func raise(_i: int, health: float, _lost := false) -> void:
	run.mods.damage_taken_mult = 1.0
	perks_changed(0)
	player.health.damageable.health = health
	player.health._publish()
	game.announce("BACK ON YOUR FEET", &"good")
	_shove()

func move_back(_i: int, at: Vector3) -> void:
	player.reset_traversal()
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.reset_physics_interpolation()

## On a zip line: the body follows the cable, walls and floors do not hold it.
func carry(_i: int, at: Vector3, velocity: Vector3) -> void:
	if not player.has_meta(&"zip_mask"):
		player.reset_traversal()
		player.set_meta(&"zip_mask", player.collision_mask)
		player.collision_mask = 0
	player.global_position = at
	player.velocity = velocity

func let_go(_i: int) -> void:
	if player.has_meta(&"zip_mask"):
		player.collision_mask = player.get_meta(&"zip_mask")
		player.remove_meta(&"zip_mask")
		player.velocity = player.velocity.limit_length(4.0)

## Clears arm's length around the player when going down and getting up.
func _shove() -> void:
	for e: Rifleman in units():
		var away := e.global_position - player.global_position
		if away.length() < 4.0 and e.mode == Rifleman.Mode.ALIVE and not e.is_entering_window():
			away.y = 0.0
			e.launch(away.normalized() * 5.5 + Vector3.UP * 2.0, {"source": "revive", "tags": []})

# ---- crew: zombies --------------------------------------------------------------------------------------------------
## Living zombies. Asked about ten times per frame, so the group is searched once per tick and frame, and again as soon as one
## of the list has died or gone. Callers must not change the list.
func units() -> Array:
	var now := Vector2i(Engine.get_physics_frames(), Engine.get_process_frames())
	if now == _units_at:
		var fresh := true
		for e: Variant in _units:
			if not is_instance_valid(e) or not e.damageable.alive or e.is_queued_for_deletion():
				fresh = false
				break
		if fresh:
			return _units
	_units_at = now
	_units = get_tree().get_nodes_in_group(&"enemy").filter(func(e: Node) -> bool:
		return e is Rifleman and not e.is_queued_for_deletion() and not e.is_dead())
	return _units

func kind_of(unit: Node3D) -> int:
	return int(unit.get_meta(&"zombie_kind", 0))

func health_share(unit: Node3D) -> float:
	return clampf(unit.damageable.health / maxf(1.0, unit.damageable.max_health), 0.05, 1.0)

func probe(unit: Node3D) -> Dictionary:
	var e := unit as Rifleman
	return {"busy": e.mode != Rifleman.Mode.ALIVE, "entering": e.is_entering_window(),
		"attacking": e._melee_t > 0.0 or e.react.staggered(), "at": e.aim_point() if e.mode == Rifleman.Mode.RAGDOLL else e.global_position}

func spawn(kind: int, entry: Dictionary, share: float, pace: int) -> Node3D:
	_count += 1
	var e := EnemyArena.RIFLEMAN.instantiate() as Rifleman
	e.equipment_seed = hash([run.seed_, game.wave, _count])
	e.config = Rules.config(game.wave, kind, pace, Rules.own_tempo(e.equipment_seed))
	e.set_meta(Match.PACE, pace)
	e.variant = e.config.role
	e.set_meta(&"husk_look", posmod(_count + game.wave * 2 + run.seed_, 5))
	e.set_meta(&"zombie_kind", kind)
	e.position = run.arena.to_local(entry.outside)
	Special.prepare(e, kind)
	run.arena.add_child(e)
	Special.dress(e, kind)
	_units_at = -Vector2i.ONE
	e.damageable.health = e.damageable.max_health * share
	e.damageable.damaged.connect(_limit.bind(e))
	e.trauma.severed.connect(func(zone: StringName, _event: Dictionary) -> void:
		if zone != &"head" and not e.is_dead():
			game.limb_off(_seat_hitting(e)))
	e.home = entry.inside
	reenter(e, entry)
	if kind == Rules.Kind.TYRANT:
		boss = e
		shock = Shock.new()
		e.add_child(shock)
		shock.setup(e, player)
		game.announce("BLOOM TYRANT", &"warn")
		game.tyrant_came.emit(e)
	return e

## Whose hit is being resolved, for the points of a lost limb.
func _seat_hitting(_e: Rifleman) -> int:
	return 0

## Hazards and thrown bodies hurt, but only up to a limit. Runs before Damageable decides about death.
func _limit(_amount: float, info: Dictionary, e: Rifleman) -> void:
	var most := Rules.damage_limit(info, kind_of(e), e.damageable.max_health)
	var before := float(info.get("health_before", e.damageable.health))
	if before - e.damageable.health > most:
		e.damageable.health = before - most
		info["lethal"] = e.damageable.health <= 0.0

func reenter(unit: Node3D, entry: Dictionary) -> void:
	var e := unit as Rifleman
	if entry.rise:
		e.enter_ground(entry.inside, player.global_position, Rules.TUNE.riser_seconds)
	else:
		e.enter_window(entry.outside, entry.inside, float(entry.sill))
		e.hunt.gate = entry.gate
		e.hunt.tear_left = Rules.TUNE.tear_seconds
	e.brain.notify_hurt(player.global_position, 1.0)

func recall(unit: Node3D) -> void:
	unit.remove_from_group(&"enemy")
	unit.queue_free()

func slay(unit: Node3D, _seat: int, how: StringName) -> void:
	if how == &"trap" and kind_of(unit) == Rules.Kind.TYRANT:
		unit.damageable.take_damage(unit.damageable.max_health * Rules.TUNE.tyrant_share * 0.5, {"source": "trap", "zombie_how": how, "point": unit.global_position + Vector3.UP, "dir": Vector3.UP})
		return
	unit.damageable.take_damage(unit.damageable.health + 1.0, {"source": "trap", "zombie_how": how, "point": unit.global_position + Vector3.UP, "dir": Vector3.UP})

## Damage without a weapon: a bursting bloater. Whoever survives it is thrown away from it.
func harm(unit: Node3D, seat: int, amount: float, from: Vector3) -> void:
	var out := (unit.global_position - from) * Vector3(1, 0, 1)
	out = out.normalized() if out.length() > 0.05 else Vector3.RIGHT
	var info := {"source": "burst", "zombie_how": &"env", "point": unit.global_position + Vector3.UP * 0.9, "dir": (out + Vector3.UP * 0.4).normalized(), "impulse": 6.0}
	if seat >= 0 and seats() > 1 and body(seat) != null:
		info["attacker"] = body(seat)
	unit.damageable.take_damage(amount, info)
	if is_instance_valid(unit) and unit.damageable.alive and unit.mode == Rifleman.Mode.ALIVE and kind_of(unit) != Rules.Kind.TYRANT and not unit.is_crawling():
		unit.launch(out * 4.5 + Vector3.UP * 2.5, {"source": "burst", "tags": []})

## Stops an attack and holds the body for a moment.
func daze(unit: Node3D, seconds: float) -> void:
	var e := unit as Rifleman
	if e.mode == Rifleman.Mode.ALIVE and not e.is_dead():
		e.react.shot = false
		e.react.stagger_kind = EnemyReact.Stagger.STUMBLE
		e.react.stagger_t = maxf(e.react.stagger_t, seconds)
		e._apply_stagger(e.react.stagger_kind, e.global_basis.z)

## The last zombie of a round falls a little slower than the world. His own clock, nothing else is touched.
func linger(unit: Node3D) -> void:
	var clock := unit.get(&"local_time") as LocalTime
	if clock != null:
		clock.hit_stop(Rules.TUNE.last_kill_pace, Rules.TUNE.last_kill_seconds)

func corpse_at(unit: Node3D) -> Vector3:
	var e := unit as Rifleman
	return e.physical.hips_pos() if e.mode == Rifleman.Mode.RAGDOLL or e.is_dead() else e.global_position

func _is_player_hit(info: Dictionary) -> bool:
	var tags: Array = info.get("tags", [])
	return info.get("player_shot", false) or info.get("player_grenade", false) or tags.has("kick") or tags.has("slide_kick")

func _on_hit(target: Node, info: Dictionary) -> void:
	if not is_instance_valid(target) or not target.is_in_group(&"enemy") or not _is_player_hit(info):
		return
	var id := target.get_instance_id()
	if not info.get("lethal", false) and _last_hit.get(id, -1) != Engine.get_physics_frames():
		_last_hit[id] = Engine.get_physics_frames()
		game.hit(0, target)
	if info.get("player_grenade", false) and not info.get("lethal", false) and kind_of(target) != Rules.Kind.TYRANT \
			and float(info.get("blast_distance", INF)) <= Rules.TUNE.grenade_legs:
		_blow_leg.call_deferred(target, info.blast_origin)   # this hit is still being resolved
	if game.one_hit_left > 0.0 and not info.get("lethal", false) and kind_of(target) != Rules.Kind.TYRANT and target.damageable.alive:
		# Kicks count too while One Hit runs. Deferred: this hit is still being resolved.
		target.damageable.take_damage.call_deferred(99999.0, {"source": info.get("source", "melee"), "tags": info.get("tags", []), "point": info.get("point", target.global_position), "dir": info.get("dir", Vector3.UP)})

func _blow_leg(target: Rifleman, at: Vector3) -> void:
	if is_instance_valid(target) and not target.is_dead() and target.injury.legs_lost() == 0:      # the wound model usually took it already
		Rules.take_leg(target, at)

func _on_killed(target: Node, info: Dictionary) -> void:
	if not target is Rifleman or not target.is_in_group(&"enemy"):
		return
	var how: StringName = info.get("zombie_how", Rules.how_killed(info))
	var e := target as Rifleman
	var at: Vector3 = e.home if e.is_entering_window() or (e.hunt != null and e.hunt.left_outside(e.global_position)) else e.global_position
	var value := game.killed(0, e, how, at)
	run.score += value
	run.total_kills += 1
	run.headshots += int(how == &"head")
	run.assists += int(how in [&"env", &"trap"])
	_busy.erase(e.get_instance_id())
