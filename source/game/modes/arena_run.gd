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
var _break_left := 0.0
var _perk: Perk
var _notice := ""
var _notice_left := 0.0
var _horde_label: Label
var _stalled := 0.0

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
	var progress := preload("res://game/progress/attachment_progress.gd").new()
	add_child(progress)
	progress.start(ev)
	ev.killed.connect(_on_killed)
	ev.mode_upgrade_picked.connect(_on_picked)
	ev.player_died.connect(_on_player_died)
	if survival:
		return
	_picker = (load("res://game/ui/arena_upgrade.gd") as GDScript).new()
	_picker.name = "ArenaUpgrade"
	arena.add_child(_picker)

func start(player: Node3D) -> void:
	_player = player
	_base_motion = player.locomotion.tuning
	if survival:
		AmmoDrop.begin_survival(player.weapon_holder)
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
	if _horde_label != null:
		_horde_label.hide()
	_set_state(State.OVER)
	begin(get_tree(), randi())   # next scene reload = a fresh run (new seed, fresh modifiers)

# ---------------------------------------------------------------- rooms

func _build_room() -> void:
	if not is_inside_tree() or state != State.TRANSITION or not is_instance_valid(_player):
		return
	var def := ChunkLibrary.get_def(Wave.ROOM) if survival else pick_room(ChunkLibrary.all(), seed_, wave, _history)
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
		if survival and s.pos.y > 0.5:
			continue
		var mk := Marker3D.new()
		mk.name = "Spawn"
		mk.position = s["pos"]
		mk.add_to_group(&"enemy_spawn")
		_room_node.add_child(mk)
	if survival:
		# The warehouse's ground slots cluster in the middle. Both door landings
		# keep a distant reinforcement route available if the player camps there.
		for port: ConnectorDef in def.entries + def.exits:
			var landing := Marker3D.new()
			landing.position = port.pos - port.facing * 1.5
			landing.add_to_group(&"enemy_spawn")
			_room_node.add_child(landing)
	for c in def.cover_points:
		var cm := Marker3D.new()
		cm.name = "Cover"
		cm.position = c
		cm.add_to_group(&"cover_point")
		_room_node.add_child(cm)
	_place_player(def)
	if survival:
		_setup_horde()
		return
	_quota = quota(wave, Difficulty.scale(get_tree(), &"density"))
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
	if survival and state != State.OVER and _horde_label != null:
		_horde_tick(dt)
	if state != State.FIGHT or _player == null:
		return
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
		_clear_wave()
		return
	# Replace actors lost without a kill event so an empty room cannot strand the wave.
	if kills + alive >= _quota:
		return
	_spawn_timer -= dt
	var limit := Wave.limit(wave) if survival else MAX_ALIVE
	if survival and alive < limit:
		_stalled += dt
	if alive < limit and _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_RETRY
		if _try_spawn():
			_stalled = 0.0
			_spawn_timer = Wave.interval(wave) if survival else (OPENING_INTERVAL if alive < 2 else REINFORCEMENT_INTERVAL)

func _try_spawn() -> bool:
	var spots := get_tree().get_nodes_in_group(&"enemy_spawn")
	spots.shuffle()
	for s in spots:
		if _spot_ok(s as Node3D):
			if survival:
				_spawn_infected(s)
				return true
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
		_survival_kill(target)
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
	var point := NavigationServer3D.map_get_closest_point(nav_map, target.global_position)
	if point.distance_to(target.global_position) > TUNE.nav_tolerance:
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
	_kit_delay = TUNE.minimum_interval
	_critical_kills = 0

func _clear_wave() -> void:
	if survival:
		_set_state(State.TRANSITION)
		wave_cleared.emit(wave)
		wave += 1
		_break_left = Wave.TUNE.respite_seconds
		return
	_set_state(State.PICK)
	wave_cleared.emit(wave)
	var options := UpgradePool.roll(_rng, mods, 3)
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
	if survival and _stalled >= Wave.TUNE.visible_spawn_delay and spot.global_position.distance_to(_player.global_position) >= Wave.TUNE.visible_spawn_distance:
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
	_stalled = 0.0
	_quota = Wave.quota(wave, Difficulty.scale(get_tree(), &"density"))
	_spawn_timer = 0.0
	_set_state(State.FIGHT)
	get_tree().set_meta(META, {"seed": seed_, "wave": wave})
	wave_started.emit(wave, room_id)

func _horde_tick(dt: float) -> void:
	if is_instance_valid(_perk) and not _perk.is_queued_for_deletion() and _perk.collect(_player, dt):
		_apply_effects(UpgradePool.apply(_perk.option.id, mods))
		_notice = "%s   /   %s" % [_perk.option.name, _perk.option.desc]
		_notice_left = 3.0
		_perk.queue_free()
		_perk = null
	_notice_left -= dt
	if state == State.TRANSITION:
		_break_left -= dt
		if _break_left <= 0:
			_begin_horde()
	var status := "WAVE %02d    /    %d LEFT" % [wave, _quota - kills]
	var note := _notice if _notice_left > 0 else ""
	if state == State.TRANSITION:
		status = "WAVE %02d    /    %ds" % [wave, ceili(_break_left)]
		if note.is_empty():
			note = "ARMORY BEHIND YOU" if wave == 1 else "REGROUP  /  RESTOCK"
	if Wave.elite_wave(wave) and not _boss_dead:
		note = "BLOOM TYRANT"
		if is_instance_valid(_boss):
			note += "    %d / %d HP" % [ceili(_boss.damageable.health), ceili(_boss.damageable.max_health)]
	var text := "%s    /    %d PTS\n%s" % [status, points, note]
	if _horde_label.text != text:
		_horde_label.text = text

func _setup_horde() -> void:
	var layer := CanvasLayer.new()
	arena.add_child(layer)
	_horde_label = UiStyle.heading("", 23, UiStyle.ACCENT)
	layer.add_child(_horde_label)
	_horde_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_horde_label.offset_top = 54
	_horde_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_horde_label.add_theme_constant_override("outline_size", 6)
	_horde_label.add_theme_color_override("font_outline_color", UiStyle.INK)
	_horde_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_break_left = Wave.TUNE.intro_seconds
	var shop := (load("res://game/world/survival_shop.gd") as GDScript).new() as Node
	_room_node.add_child(shop)
	shop.setup(self)

func _spawn_infected(spot: Node3D) -> void:
	var elite := Wave.elite_wave(wave) and not _boss_dead and not is_instance_valid(_boss)
	var e := EnemyArena.RIFLEMAN.instantiate() as Rifleman
	e.variant = &"infected_elite" if elite else &"infected"
	e.config = Wave.config(wave, elite)
	e.equipment_seed = hash([seed_, wave, kills + _alive])
	e.position = arena.to_local(spot.global_position)
	e.home = spot.global_position
	arena.add_child(e)
	e.brain.notify_hurt(_player.global_position, 1.0)
	if elite:
		_boss = e

func _survival_kill(target: Node3D) -> void:
	var elite := target == _boss
	points += Wave.TUNE.elite_reward if elite else Wave.TUNE.normal_reward
	if elite:
		_boss_dead = true
	if is_instance_valid(_perk) or (not elite and _rng.randf() >= Wave.TUNE.perk_chance):
		return
	var option := Wave.perk(_rng, mods)
	if option.is_empty():
		return
	var point := target.global_position
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, point + Vector3.DOWN * 8.0, 1)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < TUNE.floor_normal:
		return
	_perk = Perk.new()
	_perk.option = option
	_room_node.add_child(_perk)
	_perk.global_position = hit.position
	_perk.reset_physics_interpolation()
