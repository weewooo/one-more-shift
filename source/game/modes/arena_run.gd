class_name ArenaRun
extends Node
## Arena roguelike run (child of EnemyArena). Waves: each wave is a seeded room built from an existing endless chunk (combat_room
## tagged defs from ChunkLibrary); clearing the wave quota offers 3 upgrades (Events.mode_upgrade_offer), the pick comes back via
## Events.mode_upgrade_picked, is applied to RunModifiers (tree meta, read by gameplay) and the next room is built in place.
## Start from the title: `ArenaRun.begin(get_tree(), seed)` then change scene to enemy_arena.tscn. Dying restarts as a new run.
## Pure helpers (pick_room, quota, mix) are static and tested headless; the node part needs a player.

signal wave_started(wave: int, room_id: StringName)
signal wave_cleared(wave: int)
signal state_changed(state: int)

enum State { FIGHT, PICK, TRANSITION, OVER }
const Difficulty := preload("res://game/settings/difficulty.gd")
const WeaponDrop := preload("res://game/combat/weapon_drop.gd")
const Wave := preload("res://game/modes/survival_wave.gd")
const Perk := preload("res://game/modes/survival_perk.gd")
var survival := false
var points := 0
var _boss: Rifleman
var _boss_dead := false
var _shock: Node
var _empty_time := 0.0
var _rescue_left := 0.0
var _break_left := 0.0
var _perk: Perk
var boost_left := 0.0
var _clear_left := 0.0
var _notice := ""
var _notice_left := 0.0
const Progress := preload("res://game/modes/arena_progress.gd")
var progress := Progress.new()
var medkit: HealthDrop
var _spawn_wait := 0.0
const Records := preload("res://game/modes/survival_records.gd")
const Breach := preload("res://game/modes/survival_breach.gd")
var _breach: Breach
var _max_ammo: Perk
var _since_ammo := 0
var _ammo_rng := RandomNumberGenerator.new()
var _survival_time := 0.0
var score := 0
var total_kills := 0
var headshots := 0
var assists := 0
var best_wave := 0
var best_score := 0

const META := &"arena_roguelike"
const MAX_ALIVE := 6
const SPAWN_RETRY := 0.15
const OPENING_INTERVAL := 0.25
const REINFORCEMENT_INTERVAL := 0.5

const TUNE := preload("res://game/data/arena_rewards.tres")
var _recovery_rng := RandomNumberGenerator.new()
var _kit_delay := 0.0
var _critical_kills := 0
var _alive := 0
var _base_motion: MovementTuning
var arena: EnemyArena
var wave := 1
var seed_ := 0
var state := State.TRANSITION
var mods: RunModifiers
var room_id: StringName = &""
var kills := 0
var _quota := 0
var _rng := RandomNumberGenerator.new()
var _room_node: Node3D
var _nav: NavigationRegion3D
var _clip: Node
var _spawn_timer := 0.0
var _offered: Array[StringName] = []
var _history: Array = []
var _player: Node3D
var _picker: Node

static func begin(tree: SceneTree, seed_value: int) -> void:
	tree.set_meta(META, {"seed": seed_value, "wave": 1})
	var initial := _fresh_mods()
	if tree.get_meta(Wave.META, false):
		initial.ammo_drop_mult = Wave.TUNE.ammo_scale
	RunModifiers.install(tree, initial)

static func end(tree: SceneTree) -> void:
	if tree.has_meta(META):
		tree.remove_meta(META)
	if tree.has_meta(Wave.META):
		tree.remove_meta(Wave.META)
	RunModifiers.clear(tree)

static func active(tree: SceneTree) -> bool:
	return tree.has_meta(META)

static func _fresh_mods() -> RunModifiers:
	return RunModifiers.new()   # arena defaults: regen off, scarce drops

## Scale each wave once at room entry. Lower density also reduces the late-wave plateau.
static func quota(w: int, density := 1.0) -> int:
	return clampi(roundi(mini(30, 5 + 2 * (w - 1)) * density), 1, 30)

## Combat rooms usable as arenas: open rooms (>= 450 m2, >= 5 spawn slots, one entry at least); corridors and stairwells are too tight.
static func eligible(defs: Array) -> Array:
	return defs.filter(func(d: ChunkDef) -> bool:
		return d.has_tag("combat_room") and d.spawn_slots.size() >= 5 and not d.entries.is_empty() and d.bounds.size.x * d.bounds.size.z >= 450.0)

## Deterministic per (seed, wave); avoids the last two rooms when the pool allows.
static func pick_room(defs: Array, seed_value: int, w: int, recent: Array = []) -> ChunkDef:
	var pool := eligible(defs)
	if pool.is_empty():
		return null
	pool.sort_custom(func(a: ChunkDef, b: ChunkDef) -> bool: return String(a.id) < String(b.id))
	var fresh: Array = pool.filter(func(d: ChunkDef) -> bool: return not recent.has(d.id))
	if fresh.is_empty():
		fresh = pool
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, w])
	return fresh[r.randi() % fresh.size()]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var tree := get_tree()
	survival = tree.get_meta(Wave.META, false)
	var m: Dictionary = tree.get_meta(META, {"seed": randi(), "wave": 1})
	seed_ = int(m["seed"])
	wave = int(m.get("wave", 1))
	mods = RunModifiers.of(tree)
	if not tree.has_meta(RunModifiers.META):
		mods = _fresh_mods()
		RunModifiers.install(tree, mods)
	_rng.seed = hash([seed_, "upgrades"])
	_recovery_rng.seed = hash([seed_, "medkits"])
	var ev := _events()
	var attachment_tracker := preload("res://game/progress/attachment_progress.gd").new()
	add_child(attachment_tracker)
	attachment_tracker.start(ev)
	ev.killed.connect(_on_killed)
	ev.mode_upgrade_picked.connect(_on_picked)
	ev.player_died.connect(_on_player_died)
	if survival:
		_ammo_rng.seed = hash([seed_, "supply"])
		ev.hit.connect(_on_survival_hit)
		return
	progress.read_best()
	best_score = progress.record_score
	best_wave = progress.record_wave
	ev.skillshot.connect(_skill_bonus)
	_picker = (load("res://game/ui/arena_upgrade.gd") as GDScript).new()
	_picker.name = "ArenaUpgrade"
	arena.add_child(_picker)
	var tracker := (load("res://game/ui/arena_tracker.gd") as GDScript).new() as Control
	tracker.run = self
	_picker.add_child(tracker)

func start(player: Node3D) -> void:
	_player = player
	_base_motion = player.locomotion.tuning
	_build_room()

func _exit_tree() -> void:
	var ev := _events()
	if ev.killed.is_connected(_on_killed):
		ev.killed.disconnect(_on_killed)
	if ev.mode_upgrade_picked.is_connected(_on_picked):
		ev.mode_upgrade_picked.disconnect(_on_picked)
	if ev.player_died.is_connected(_on_player_died):
		ev.player_died.disconnect(_on_player_died)

func _on_player_died() -> void:
	if state == State.OVER:
		return
	if survival:
		var best := Records.save(wave, score, total_kills, headshots, assists)
		best_wave = best.wave
		best_score = best.score
	else:
		progress.record(wave, score)
		best_score = progress.record_score
		best_wave = progress.record_wave
	_set_state(State.OVER)
	begin(get_tree(), randi())   # next scene reload = a fresh run (new seed, fresh modifiers)

# ---------------------------------------------------------------- rooms

func _build_room() -> void:
	if not is_inside_tree() or state != State.TRANSITION or not is_instance_valid(_player):
		return
	var def: ChunkDef = (load("res://game/world/survival_compound.gd") as GDScript).definition() if survival else pick_room(ChunkLibrary.all(), seed_, wave, _history)
	if def == null:
		push_error("ArenaRun: no eligible chunk")
		return
	if is_instance_valid(_room_node):
		_player.reset_traversal()
		_clear_room()
	room_id = def.id
	_history.append(def.id)
	if _history.size() > 2:
		_history.pop_front()
	_room_node = (load(def.scene_path) as PackedScene).instantiate() as Node3D
	_room_node.name = "Room%d_%s" % [wave, def.id]
	ChunkLibrary.bake_nav(def)
	_nav = NavigationRegion3D.new()
	_nav.name = "Nav"
	_nav.navigation_mesh = def.nav_mesh
	_room_node.add_child(_nav)
	(_room_node as ChunkBase).build_static()
	arena.add_child(_room_node)
	arena.nav_region = _nav
	if _room_node.has_method("build_dynamic"):
		_room_node.call_deferred("build_dynamic")
	# player-only containment: the chunk's open connectors lead into void
	var b := def.bounds.grow(0.5)
	_clip = FallGuard.add_clip_box(arena, b)
	# spawn markers from the chunk's slots (EnemyArena._spot_ok keeps them out of the player's view)
	for s in def.spawn_slots:
		if survival:
			continue
		var mk := Marker3D.new()
		mk.name = "Spawn"
		mk.position = s["pos"]
		mk.add_to_group(&"enemy_spawn")
		_room_node.add_child(mk)
	for c in def.cover_points:
		var cm := Marker3D.new()
		cm.name = "Cover"
		cm.position = c
		cm.add_to_group(&"cover_point")
		_room_node.add_child(cm)
	_place_player(def)
	var guard := arena.get_node_or_null("FallGuard") as FallGuard
	if guard:
		guard.enter_room(def.bounds, _player.global_position)
	if survival:
		_setup_horde()
		return
	_quota = quota(wave, Difficulty.scale(get_tree(), &"density"))
	progress.begin(seed_, wave, _quota)
	_spawn_wait = 0.0
	_spawn_timer = SPAWN_RETRY
	kills = 0
	_set_state(State.FIGHT)
	get_tree().set_meta(META, {"seed": seed_, "wave": wave})
	wave_started.emit(wave, room_id)

func _clear_room() -> void:
	for group in [&"enemy", &"enemy_grenade", &"ammo_drop", &"health_drop"]:
		get_tree().call_group(group, &"queue_free")
	# Dropped guns and knives are siblings of the corpse. Removing it skips its fade cleanup.
	for item in arena.get_children():
		if item is WeaponDrop:
			item.queue_free()
	if is_instance_valid(_room_node):
		_room_node.queue_free()
	if is_instance_valid(_clip):
		_clip.queue_free()

func _place_player(def: ChunkDef) -> void:
	var entry := def.entries[0] as ConnectorDef
	var p := entry.pos + Vector3(0, 0.2, 0) - entry.facing * 2.0   # step 2 m into the room
	_player.global_position = p
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	var rig := _player.get_node_or_null("CameraRig")
	if rig != null:
		# Entry normals point outwards. A zero yaw camera already looks down -Z.
		rig.yaw = atan2(entry.facing.x, entry.facing.z)
		rig.pitch = 0.0
		rig.global_rotation = Vector3(0, rig.yaw, 0)

# ---------------------------------------------------------------- wave flow

func _physics_process(dt: float) -> void:
	if survival and state != State.OVER and _breach != null:
		_horde_tick(dt)
	if state != State.FIGHT or _player == null:
		return
	if not survival:
		_notice_left = maxf(0.0, _notice_left - dt)
	_kit_delay = maxf(0.0, _kit_delay - dt)
	mods.update_reload(_player.locomotion.is_sliding())
	var alive := 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and not e.is_dead() and not e.is_queued_for_deletion():
			alive += 1
			if e.ai_enabled and e.brain.state == EnemyBrain.State.IDLE and e.brain.time_in_state > 2.0:
				e.brain.notify_hurt(_player.global_position, 1.0)   # no camping: idle enemies get pulled in
	_alive = alive
	if kills >= _quota and alive == 0:
		# Let the final hit, ragdoll and score land before the draft freezes the scene.
		if not survival:
			if _clear_left == 0.0:
				_clear_left = TUNE.clear_seconds
				_classic_notice("WAVE %02d   /   CLEAR" % wave)
			_clear_left = maxf(0.0, _clear_left - dt)
			if _clear_left > 0.0:
				return
		_clear_wave()
		return
	if survival:
		_breach.advance(dt, self, alive)
		return
	# Replace actors lost without a kill event so an empty room cannot strand the wave.
	if kills + alive >= _quota:
		return
	if alive == 0:
		_spawn_wait += dt
	_spawn_timer -= dt
	if alive < MAX_ALIVE and _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_RETRY
		if _try_spawn():
			_spawn_wait = 0.0
			_spawn_timer = OPENING_INTERVAL if alive < 2 else maxf(TUNE.fast_reinforcement, REINFORCEMENT_INTERVAL - (wave - 1) * TUNE.reinforcement_step)

func _try_spawn() -> bool:
	var spots := get_tree().get_nodes_in_group(&"enemy_spawn")
	spots.shuffle()
	for s in spots:
		if _spot_ok(s as Node3D):
			arena.room_number = 1 + (wave - 1) / 2   # enemy mix ramps every two waves
			arena.spawn_at(s as Node3D, _rng.randf() < 0.4)
			return true
	return false

static func kit_chance(fraction: float, w: int, pressure: int, difficulty: float,
		mult: float, misses: int, blocked: bool) -> float:
	if blocked or fraction <= 0.0 or fraction >= 1.0:
		return 0.0
	if fraction <= TUNE.critical_fraction and misses >= TUNE.mercy_kills:
		return 1.0
	var bonus := minf(TUNE.maximum_bonus, w * TUNE.wave_bonus + pressure * TUNE.pressure_bonus)
	var need := (1.0 - fraction) * TUNE.critical_bonus
	return minf(TUNE.chance_limit, HealthDrop.chance(mult) * need * (1.0 + bonus) * difficulty)

func _on_killed(target: Node, info: Dictionary) -> void:
	if state != State.FIGHT or not target is Node3D or not target.is_in_group(&"enemy"):
		return
	kills += 1
	if survival:
		_survival_kill(target, info)
	else:
		_classic_kill(info)
	if info.get("source") == "hazard" or info.has("hazard_id"):
		mods.trap_reward()
	if kills >= _quota or not is_instance_valid(_player):
		return
	var hp: Damageable = _player.health.damageable
	var fraction := hp.health / hp.max_health
	var blocked := _kit_delay > 0.0 or get_tree().has_group(&"health_drop")
	if fraction > TUNE.critical_fraction:
		_critical_kills = 0
	elif not blocked:
		_critical_kills += 1
	var chance := kit_chance(fraction, wave, _alive, Difficulty.scale(get_tree(), &"regen"),
		mods.health_drop_mult, _critical_kills, blocked)
	if chance <= 0.0 or (chance < 1.0 and _recovery_rng.randf() >= chance):
		return
	var nav_map := _nav.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return
	var origin: Vector3 = (target as Node3D).global_position
	var point: Vector3 = origin
	if not survival:
		point = _reachable_kit(nav_map, point)
		if not point.is_finite():
			return
	point = NavigationServer3D.map_get_closest_point(nav_map, point)
	if survival and point.distance_to(origin) > TUNE.nav_tolerance:
		return
	var probe := Vector3.UP * TUNE.floor_probe
	var query := PhysicsRayQueryParameters3D.create(point + probe, point - probe, 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < TUNE.floor_normal or point.distance_to(hit.position) > TUNE.nav_tolerance:
		return
	var kit := HealthDrop.new()
	_room_node.add_child(kit)
	kit.global_position = hit.position + Vector3.UP * TUNE.floor_offset
	kit.reset_physics_interpolation()
	if not survival:
		medkit = kit
		kit.tree_exiting.connect(_kit_removed.bind(kit), CONNECT_ONE_SHOT)
		_classic_notice("MEDKIT   /   FOLLOW THE CROSS")
	_kit_delay = TUNE.minimum_interval
	_critical_kills = 0

func _clear_wave() -> void:
	if survival:
		_set_state(State.TRANSITION)
		wave_cleared.emit(wave)
		wave += 1
		_break_left = Wave.TUNE.respite_seconds
		Sfx.survival_cue(_player, _player.global_position, &"clear")
		var hp: Damageable = _player.health.damageable
		var missing := hp.max_health * Wave.TUNE.breather_ceiling - hp.health
		if missing > 0:
			_player.health.restore(minf(missing, Wave.TUNE.breather_heal))
		return
	score += progress.finish_wave()
	var needs := _supply_state()
	var aid := PackedStringArray()
	if needs.low_ammo and _player.weapon_holder.add_ammo(TUNE.wave_ammo_floor, false):
		aid.append("Reserve ammo")
	if needs.hp <= TUNE.critical_fraction:
		_player.health.restore(TUNE.critical_heal)
		aid.append("+%d HP" % TUNE.critical_heal)
	_notice = "   /   ".join(aid)
	_notice_left = TUNE.notice_seconds
	_set_state(State.PICK)
	wave_cleared.emit(wave)
	var options := UpgradePool.roll(_rng, mods, 3, _supply_state())
	_offered.clear()
	for option in options:
		_offered.append(option.id)
	if options.is_empty():
		_offered.append(&"")
		_on_picked(&"")
		return
	_events().mode_upgrade_offer.emit(options)

func _on_picked(id: StringName) -> void:
	if state != State.PICK or not _offered.has(id):
		return
	_offered.clear()
	_set_state(State.TRANSITION)
	if id != &"":
		_apply_effects(UpgradePool.apply(id, mods))
	wave += 1
	_build_room.call_deferred()

func _apply_effects(fx: Dictionary) -> void:
	if _player == null:
		return
	if _base_motion != null:
		var motion := mods.movement(_base_motion)
		if not survival and mods.count(&"wall_relay") > 0:
			motion.wallrun_max_time += TUNE.wall_seconds
		_player.locomotion.tuning = motion
		_player.grapple.tuning = motion
	var h = _player.get("health")
	if h != null and h.damageable != null:
		var dmg: Damageable = h.damageable
		dmg.max_health = h.tuning.max_health + mods.max_health_bonus
		if fx.has("heal"):
			dmg.heal(float(fx["heal"]))
		_events().health_changed.emit(dmg.health, dmg.max_health)
	if fx.has("ammo_mags"):
		var wh = _player.get("weapon_holder")
		if wh != null:
			wh.add_ammo(float(fx["ammo_mags"]), false)

func _set_state(s: int) -> void:
	state = s as State
	state_changed.emit(s)

func _events() -> Node:
	return get_node("/root/Events")

const MIN_SPAWN_DIST := 11.0   ## rooms are smaller than the old 50 x 40 hall

## Same rule as EnemyArena.spawn_allowed (out of view or no line of sight), shorter distance; never on top of another enemy.
func _spot_ok(spot: Node3D) -> bool:
	if _player.global_position.distance_squared_to(spot.global_position) < MIN_SPAWN_DIST * MIN_SPAWN_DIST:
		return false
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if not enemy.is_queued_for_deletion() and not enemy.is_dead() and enemy.global_position.distance_squared_to(spot.global_position) < 4.0:
			return false
	if _spawn_wait >= TUNE.spawn_grace and _player.global_position.distance_to(spot.global_position) >= TUNE.distant_spawn:
		return true
	var cam := _player.get_node_or_null("CameraRig/Camera3D") as Camera3D
	var fwd: Vector3 = -cam.global_basis.z if cam != null else -_player.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(_player.global_position + Vector3(0, 1.6, 0), spot.global_position + Vector3(0, 1.6, 0), 1)
	var clear := arena.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return EnemyArena.spawn_allowed(_player.global_position, fwd, spot.global_position, clear, MIN_SPAWN_DIST)


func spend_points(cost: int) -> bool:
	if not survival or state == State.OVER or cost <= 0 or cost > points:
		return false
	points -= cost
	return true

func _begin_horde() -> void:
	kills = 0
	_boss = null
	_boss_dead = false
	_breach.begin()
	Sfx.survival_cue(_player, _player.global_position, &"elite_wave" if Wave.elite_wave(wave) else &"wave")
	_quota = Wave.quota(wave, Difficulty.scale(get_tree(), &"density"))
	_spawn_timer = 0.0
	_set_state(State.FIGHT)
	get_tree().set_meta(META, {"seed": seed_, "wave": wave})
	wave_started.emit(wave, room_id)

func _horde_tick(dt: float) -> void:
	_breach.repair_tick(dt, self)
	_survival_time += dt
	if boost_left > 0.0:
		boost_left = maxf(0.0, boost_left - dt)
		if boost_left == 0.0:
			Wave.set_boost(mods, &"")
	var holder: Node = _player.weapon_holder
	if is_instance_valid(_max_ammo) and not _max_ammo.is_queued_for_deletion() and _max_ammo.collect(_player, dt):
		holder.grant_max_ammo()
		Sfx.survival_cue(_player, _player.global_position, &"max_ammo")
		_notice = "MAX AMMO   /   RESERVES FULL"
		_notice_left = 4.0
		_max_ammo.queue_free()
		_max_ammo = null
	_rescue_left = maxf(0.0, _rescue_left - dt)
	_empty_time = _empty_time + dt if holder.total_ammo() == 0 else 0.0
	if _empty_time >= Wave.TUNE.dry_seconds and _rescue_left <= 0.0:
		var rounds := Wave.rescue(holder.states, holder.current)
		if rounds > 0:
			holder._publish_ammo()
			_rescue_left = Wave.TUNE.rescue_interval
			_empty_time = 0.0
			_notice = "LAST RESERVE   /   +%d AMMO" % rounds
			_notice_left = 3.0
	if is_instance_valid(_perk) and not _perk.is_queued_for_deletion() and _perk.collect(_player, dt):
		Wave.set_boost(mods, _perk.option.id)
		boost_left = Wave.TUNE.boost_seconds
		Sfx.survival_cue(_player, _player.global_position, &"perk")
		_notice = "%s   /   %s   ·   %ds" % [_perk.option.name, _perk.option.desc, ceili(boost_left)]
		_notice_left = 3.0
		_perk.queue_free()
		_perk = null
	_notice_left -= dt
	if state == State.TRANSITION:
		_break_left -= dt
		if _break_left <= 0:
			_begin_horde()

func _setup_horde() -> void:
	points = Wave.TUNE.wallet
	var best := Records.read()
	best_wave = best.wave
	best_score = best.score
	_break_left = Wave.TUNE.intro_seconds
	_breach = Breach.new()
	_breach.setup(_room_node, seed_)
	var shop := (load("res://game/world/survival_shop.gd") as GDScript).new() as Node
	_room_node.add_child(shop)
	shop.setup(self)
	_breach.shop = shop
	Sfx.survival_cue(_player, _player.global_position, &"opening")

func _spawn_infected(window: Dictionary) -> void:
	var elite := Wave.elite_wave(wave) and not _boss_dead and not is_instance_valid(_boss)
	var index := int(window.get("encounter_index", 0))
	var fast := not elite and Wave.runner(wave, index)
	var e := EnemyArena.RIFLEMAN.instantiate() as Rifleman
	e.config = Wave.config(wave, elite, fast)
	e.variant = e.config.role
	e.equipment_seed = hash([seed_, wave, index])
	e.set_meta(&"husk_look", posmod(index + wave * 2 + seed_, 5))
	e.position = arena.to_local(window.outside)
	arena.add_child(e)
	e.home = window.inside
	if window.get("kind") == &"rise":
		e.enter_ground(window.inside, _player.global_position, float(window.duration) - float(window.warning))
	else:
		e.enter_window(window.outside, window.inside, float(window.get("sill", 0.9)))
	e.brain.notify_hurt(_player.global_position, 1.0)
	if elite:
		_boss = e
		_shock = (load("res://game/modes/survival_shock.gd") as GDScript).new()
		e.add_child(_shock)
		_shock.setup(e, _player)

func _on_survival_hit(target: Node, info: Dictionary) -> void:
	if state == State.FIGHT and is_instance_valid(target) and target.is_in_group(&"enemy") and info.get("player_shot", false):
		target.set_meta(&"survival_hit", _survival_time)

func _survival_kill(target: Node3D, info: Dictionary) -> void:
	var elite := target == _boss
	var assisted := _survival_time - float(target.get_meta(&"survival_hit", -INF)) <= Wave.TUNE.assist_window
	var payout := Wave.payout(info, elite, assisted)
	points += payout.value
	score += payout.value
	total_kills += 1
	headshots += int(payout.head)
	assists += int(payout.assist)
	if elite:
		_boss_dead = true
	if payout.head or payout.assist or elite:
		_notice = "%s   +%d" % ["BLOOM TYRANT" if elite else ("HEADSHOT" if payout.head else "ASSIST"), payout.value]
		_notice_left = 1.25
	_since_ammo += 1
	var point: Vector3 = info.get("point", target.global_position)
	var landing: Vector3 = target.get("home") if target is Rifleman else target.global_position
	if not is_instance_valid(_max_ammo) and (_since_ammo >= Wave.TUNE.max_ammo_mercy or _ammo_rng.randf() < Wave.TUNE.max_ammo_chance):
		_max_ammo = _drop_token({"id": Perk.MAX_AMMO, "name": "MAX AMMO"}, point, landing)
		if is_instance_valid(_max_ammo):
			_since_ammo = 0
			_notice = "MAX AMMO   /   GOLD CACHE"
			_notice_left = 3.0
			return
	if is_instance_valid(_perk) or boost_left > 0.0 or (not elite and _rng.randf() >= Wave.TUNE.perk_chance):
		return
	var option := Wave.perk(_rng, mods)
	if option.is_empty():
		return
	_perk = _drop_token(option, point, landing)
	if not is_instance_valid(_perk):
		return
	var second := Wave.perk(_rng, mods, option.id)
	if second.is_empty():
		return
	for dir in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var alternate := _token_floor(_perk.global_position + dir * Wave.TUNE.choice_spacing)
		if alternate.is_finite() and absf(alternate.y - _perk.global_position.y) < 0.4:
			var line := PhysicsRayQueryParameters3D.create(_perk.global_position + Vector3.UP, alternate + Vector3.UP, 1)
			if not _player.get_world_3d().direct_space_state.intersect_ray(line).is_empty():
				continue
			var other := Perk.new()
			other.option = second
			_perk.add_child(other)
			other.global_position = alternate
			other.reset_physics_interpolation()
			_perk.alternate = other
			_notice = "CHOOSE ONE   /   WALK OVER A PERK"
			_notice_left = 3.0
			break

func _token_floor(point: Vector3) -> Vector3:
	var map := _nav.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3.INF
	var nav := NavigationServer3D.map_get_closest_point(map, point)
	if Vector2(nav.x - point.x, nav.z - point.z).length() > TUNE.nav_tolerance:
		return Vector3.INF
	var ray := PhysicsRayQueryParameters3D.create(nav + Vector3.UP, nav + Vector3.DOWN * TUNE.floor_probe, 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < TUNE.floor_normal or nav.distance_to(hit.position) > TUNE.nav_tolerance:
		return Vector3.INF
	return hit.position

func _drop_token(option: Dictionary, point: Vector3, landing: Vector3) -> Perk:
	var floor_pos := _token_floor(point)
	if not floor_pos.is_finite():
		floor_pos = _token_floor(landing)
	if not floor_pos.is_finite():
		return null
	var token := Perk.new()
	token.option = option
	_room_node.add_child(token)
	token.global_position = floor_pos
	token.reset_physics_interpolation()
	Sfx.survival_cue(_player, floor_pos, &"perk_drop")
	return token


func _classic_notice(text: String) -> void:
	_notice = text
	_notice_left = TUNE.notice_seconds

func _skill_bonus(award: Dictionary) -> void:
	if survival or state != State.FIGHT:
		return
	var gain := int(award.get("points", 0))
	progress.skill_score += gain
	progress.wave_score += gain
	score += gain

func _classic_kill(info: Dictionary) -> void:
	var result := progress.kill(info, mods)
	total_kills += 1
	headshots += int(result.headshot)
	score += result.points
	var notes: PackedStringArray = result.effects
	if result.ammo > 0 and _player.weapon_holder.add_ammo(result.ammo, false):
		notes.append("+AMMO")
	if result.heal > 0:
		var hp: Damageable = _player.health.damageable
		var amount := minf(hp.max_health - hp.health, result.heal)
		if amount > 0.0:
			_player.health.restore(amount)
			notes.append("+%d HP" % ceili(amount))
	if not notes.is_empty():
		_classic_notice("   /   ".join(notes))

func _supply_state() -> Dictionary:
	var hp: Damageable = _player.health.damageable
	var stocked := true
	var mags := 0.0
	for s: WeaponState in _player.weapon_holder.states:
		stocked = stocked and s.reserve >= s.def.reserve_max
		mags += float(s.mag + s.reserve) / s.mag_cap()
	return {"hp": hp.health / hp.max_health, "full_ammo": stocked, "low_ammo": mags <= 1.0}

func _reachable_kit(nav_map: RID, origin: Vector3) -> Vector3:
	var start := NavigationServer3D.map_get_closest_point(nav_map, _player.global_position)
	var candidates: Array[Vector3] = [origin]
	# A kill over a void or behind disconnected cover rolls only once.
	# Nearby cover markers offer alternative places on the same player's island.
	var nearby := get_tree().get_nodes_in_group(&"cover_point")
	nearby.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(origin) < b.global_position.distance_squared_to(origin))
	for i in mini(nearby.size(), TUNE.alternative_sites):
		candidates.append(nearby[i].global_position)
	for candidate in candidates:
		var nav := NavigationServer3D.map_get_closest_point(nav_map, candidate)
		if nav.distance_to(start) < TUNE.minimum_kit_distance or nav.distance_to(candidate) > TUNE.nav_tolerance:
			continue
		var path := NavigationServer3D.map_get_path(nav_map, start, nav, true)
		if not Progress.reachable(path, start, nav):
			continue
		var floor_point := _token_floor(nav)
		if floor_point.is_finite() and floor_point.distance_to(nav) <= TUNE.path_tolerance:
			return floor_point
	return Vector3.INF

func _kit_removed(kit: HealthDrop) -> void:
	if state == State.FIGHT and kit.collected:
		_classic_notice("MEDKIT   /   HEALTH RESTORED")
