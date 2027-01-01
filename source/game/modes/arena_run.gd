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
const Rules := preload("res://game/modes/survival_rules.gd")
const Solo := preload("res://game/modes/survival_solo.gd")
var survival := false
var solo: Solo               ## zombie match; it writes wave, points, kills and the fields below for HUD, bot and summary
var points := 0
var _boss: Rifleman
var _break_left := 0.0
var _clear_left := 0.0
var _notice := ""
var _notice_left := 0.0
const Progress := preload("res://game/modes/arena_progress.gd")
var progress := Progress.new()
var medkit: HealthDrop
var _spawn_wait := 0.0
const Records := preload("res://game/modes/survival_records.gd")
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
var _picker: Node             ## ArenaUpgrade, untyped and loaded by path: `-s` runs compile this before the autoloads exist
var aid_health := 0          ## what the last wave gave for free, for the perk choice
var aid_rounds := 0

static func begin(tree: SceneTree, seed_value: int) -> void:
	tree.set_meta(META, {"seed": seed_value, "wave": 1})
	var initial := _fresh_mods()
	RunModifiers.install(tree, initial)

static func end(tree: SceneTree) -> void:
	if tree.has_meta(META):
		tree.remove_meta(META)
	if tree.has_meta(Rules.META):
		tree.remove_meta(Rules.META)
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
	survival = tree.get_meta(Rules.META, false)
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
		var record := Records.read()
		best_wave = record.wave
		best_score = record.score
		return
	progress.read_best()
	best_score = progress.record_score
	best_wave = progress.record_wave
	ev.skillshot.connect(_skill_bonus)
	_picker = (load("res://game/ui/arena_upgrade.gd") as GDScript).new()
	_picker.name = "ArenaUpgrade"
	arena.add_child(_picker)
	state_changed.connect(_picker.run_moved)
	wave_started.connect(_picker.room_stands)
	var tracker := (load("res://game/ui/arena_tracker.gd") as GDScript).new() as Control
	tracker.run = self
	_picker.add_child(tracker)

func start(player: Node3D) -> void:
	_player = player
	_base_motion = player.locomotion.tuning
	if survival:
		solo = load("res://game/net/modes/zombie_crew.gd").new() if NetShare.online() else Solo.new()
		solo.name = "ZombieSolo"
		add_child(solo)
		room_id = &"zombie"
		if not solo.start(self, player, seed_, wave):
			solo.queue_free()
			solo = null
		return
	_build_room()

func _exit_tree() -> void:
	_drop_next()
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
	var def: ChunkDef = pick_room(ChunkLibrary.all(), seed_, wave, _history)
	if def == null:
		push_error("ArenaRun: no eligible chunk")
		return
	var old := _room_node
	room_id = def.id
	_history.append(def.id)
	if _history.size() > 2:
		_history.pop_front()
	_room_node = _take_next(def)
	if _room_node == null:
		_room_node = _make_room(load(def.scene_path) as PackedScene, def)
	_room_node.name = "Room%d_%s" % [wave, def.id]
	_nav = _room_node.get_node("Nav") as NavigationRegion3D
	if is_instance_valid(old):
		_player.reset_traversal()
		_clear_room(old)
		if not await _swap(old, _room_node as ChunkBase):
			return
	else:
		arena.add_child(_room_node)
		_room_node.call_deferred("build_dynamic")
	arena.nav_region = _nav
	# player-only containment: the chunk's open connectors lead into void
	var b := def.bounds.grow(0.5)
	_clip = FallGuard.add_clip_box(arena, b)
	# spawn markers from the chunk's slots (EnemyArena._spot_ok keeps them out of the player's view)
	for s in def.spawn_slots:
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
	_quota = quota(wave, Difficulty.scale(get_tree(), &"density"))
	progress.begin(seed_, wave, _quota)
	_spawn_wait = 0.0
	_spawn_timer = SPAWN_RETRY
	kills = 0
	_set_state(State.FIGHT)
	get_tree().set_meta(META, {"seed": seed_, "wave": wave})
	wave_started.emit(wave, room_id)
	_prepare_next()

# The next room is known as soon as this one stands. It is built on another thread during the fight: built in place it stopped the
# picture for as long as the whole room takes.
var _next := {}               ## {def, task, out: {node}}

static func _make_room(scene: PackedScene, def: ChunkDef) -> ChunkBase:
	var room := ChunkLibrary.build_node(scene)
	ChunkLibrary.bake_nav(def)
	var nav := NavigationRegion3D.new()
	nav.name = "Nav"
	nav.navigation_mesh = def.nav_mesh
	room.add_child(nav)
	return room

func _prepare_next() -> void:
	_drop_next()
	var def := pick_room(ChunkLibrary.all(), seed_, wave + 1, _history)
	if def == null or ResourceLoader.load_threaded_request(def.scene_path) != OK:
		return
	var job := {"def": def, "task": -1, "out": {}}
	_next = job
	while ResourceLoader.load_threaded_get_status(def.scene_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var t := GenProf.t()
	var scene := ResourceLoader.load_threaded_get(def.scene_path) as PackedScene
	GenProf.mark("arena.next_read", t)
	if scene == null or not is_same(_next, job) or not is_inside_tree():
		return
	var out: Dictionary = job.out                 # only the thread writes into it
	job.task = WorkerThreadPool.add_task(func() -> void: out["node"] = _make_room(scene, def), false, "next arena room")

## True while the room that is wanted next is still being built.
func _next_busy() -> bool:
	return not _next.is_empty() and (int(_next.task) < 0 or not WorkerThreadPool.is_task_completed(_next.task))

func _take_next(def: ChunkDef) -> ChunkBase:
	if _next.is_empty() or _next.def != def or int(_next.task) < 0:
		_drop_next()
		return null
	var job := _next
	_next = {}
	WorkerThreadPool.wait_for_task_completion(job.task)
	return job.out.get("node")

func _drop_next() -> void:
	var job := _next
	_next = {}
	if not job.is_empty() and int(job.task) >= 0:
		WorkerThreadPool.wait_for_task_completion(job.task)
		if job.out.get("node") != null:
			job.out["node"].free()

## The old room goes and the new one comes in portions, a few frames in the dark. In one frame both together took 25 to 50 ms.
## False when the run has ended meanwhile.
const SWAP_US := 2500          ## and more where a frame takes long anyway

func _swap(old: Node3D, room: ChunkBase) -> bool:
	var parts := room.get_children()
	for part in parts:
		room.remove_child(part)
	_player.set_physics_process(false)          # the floor is gone for a moment
	var us := SWAP_US
	var t0 := Time.get_ticks_usec()
	room.build_dynamic_begin()                 # its holder is the last part to come
	parts.append(room._dyn)
	room.remove_child(room._dyn)
	arena.add_child(room)
	while true:
		if Time.get_ticks_usec() - t0 > us:
			await get_tree().process_frame
			t0 = Time.get_ticks_usec()
			if not is_inside_tree() or state != State.TRANSITION or not is_instance_valid(_player):
				if is_instance_valid(_player):
					_player.set_physics_process(true)
				for part: Node in parts:
					part.free()
				return false
			us = clampi(int(get_process_delta_time() * 1000000.0 / 3.0), SWAP_US, SWAP_US * 5)
		if is_instance_valid(old):
			var props := old.get_node_or_null("Dynamic")
			if props != null and props.get_child_count() > 0:
				props.get_child(-1).free()
			elif old.get_child_count() > 0:
				old.get_child(-1).free()
			else:
				old.free()
		elif not parts.is_empty():
			room.add_child(parts.pop_front())
		elif room.build_dynamic_step(500):
			break
	_player.set_physics_process(true)
	return true

func _clear_room(old: Node3D) -> void:
	# Hidden at once: what is only queued would stand in the new room for one picture.
	for group in [&"enemy", &"enemy_grenade", &"ammo_drop", &"health_drop"]:
		get_tree().call_group(group, &"hide")
		get_tree().call_group(group, &"queue_free")
	# Dropped guns and knives are siblings of the corpse. Removing it skips its fade cleanup.
	for item in arena.get_children():
		if item is WeaponDrop:
			item.hide()
			item.queue_free()
	old.hide()
	old.process_mode = Node.PROCESS_MODE_DISABLED        # its props go one after the other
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
	if survival or state != State.FIGHT or _player == null:
		return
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
		if _clear_left == 0.0:
			_clear_left = TUNE.clear_seconds
			_classic_notice("WAVE %02d   /   CLEAR" % wave)
		_clear_left = maxf(0.0, _clear_left - dt)
		if _clear_left > 0.0:
			return
		_clear_wave()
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
	if survival or state != State.FIGHT or not target is Node3D or not target.is_in_group(&"enemy"):
		return
	kills += 1
	_classic_kill(info)
	if info.get("source") == "hazard" or info.has("hazard_id"):
		mods.trap_reward()
	roll_kit(target)

## A medkit for the player of this PC. For two each one rolls for himself.
func roll_kit(target: Node) -> void:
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
	var point := _reachable_kit(nav_map, origin)
	if not point.is_finite():
		return
	point = NavigationServer3D.map_get_closest_point(nav_map, point)
	var probe := Vector3.UP * TUNE.floor_probe
	var query := PhysicsRayQueryParameters3D.create(point + probe, point - probe, 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < TUNE.floor_normal or point.distance_to(hit.position) > TUNE.nav_tolerance:
		return
	var kit := HealthDrop.new()
	_room_node.add_child(kit)
	kit.global_position = hit.position + Vector3.UP * TUNE.floor_offset
	kit.reset_physics_interpolation()
	medkit = kit
	kit.tree_exiting.connect(_kit_removed.bind(kit), CONNECT_ONE_SHOT)
	_classic_notice("MEDKIT   /   FOLLOW THE CROSS")
	_kit_delay = TUNE.minimum_interval
	_critical_kills = 0

func _clear_wave() -> void:
	score += progress.finish_wave()
	var needs := _supply_state()
	var hp: Damageable = _player.health.damageable
	aid_rounds = -_player.weapon_holder.total_ammo()
	aid_health = -ceili(hp.health)
	if needs.low_ammo:
		_player.weapon_holder.add_ammo(TUNE.wave_ammo_floor, false)
	if needs.hp <= TUNE.critical_fraction:
		_player.health.restore(TUNE.critical_heal)
	aid_rounds += _player.weapon_holder.total_ammo()
	aid_health += ceili(hp.health)
	_notice = ""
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
	# Building the room stops the picture. First the picked perk arrives at its place and the old room goes dark.
	var pause: float = _picker.room_wait() if is_instance_valid(_picker) else 0.0
	if pause > 0.0:
		await get_tree().create_timer(pause, true).timeout
	while is_inside_tree() and _next_busy():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	_build_room.call_deferred()

func _apply_effects(fx: Dictionary) -> void:
	if _player == null:
		return
	if _base_motion != null:
		var motion := mods.movement(_base_motion)
		if mods.count(&"wall_relay") > 0:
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
