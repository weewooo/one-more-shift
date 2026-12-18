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
const META := &"arena_roguelike"
const MAX_ALIVE := 6
const SPAWN_RETRY := 0.15
const OPENING_INTERVAL := 0.25
const REINFORCEMENT_INTERVAL := 0.5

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
	RunModifiers.install(tree, _fresh_mods())

static func end(tree: SceneTree) -> void:
	if tree.has_meta(META):
		tree.remove_meta(META)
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
	var m: Dictionary = tree.get_meta(META, {"seed": randi(), "wave": 1})
	seed_ = int(m["seed"])
	wave = int(m.get("wave", 1))
	mods = RunModifiers.of(tree)
	if not tree.has_meta(RunModifiers.META):
		mods = _fresh_mods()
		RunModifiers.install(tree, mods)
	_rng.seed = hash([seed_, "upgrades"])
	var ev := _events()
	var progress := preload("res://game/progress/attachment_progress.gd").new()
	add_child(progress)
	progress.start(ev)
	ev.killed.connect(_on_killed)
	ev.mode_upgrade_picked.connect(_on_picked)
	ev.player_died.connect(_on_player_died)
	_picker = (load("res://game/ui/arena_upgrade.gd") as GDScript).new()
	_picker.name = "ArenaUpgrade"
	arena.add_child(_picker)

func start(player: Node3D) -> void:
	_player = player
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
	_set_state(State.OVER)
	begin(get_tree(), randi())   # next scene reload = a fresh run (new seed, fresh modifiers)

# ---------------------------------------------------------------- rooms

func _build_room() -> void:
	if not is_inside_tree() or state != State.TRANSITION or not is_instance_valid(_player):
		return
	var def := pick_room(ChunkLibrary.all(), seed_, wave, _history)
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
	if state != State.FIGHT or _player == null:
		return
	var alive := 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and not e.is_dead() and not e.is_queued_for_deletion():
			alive += 1
			if e.ai_enabled and e.brain.state == EnemyBrain.State.IDLE and e.brain.time_in_state > 2.0:
				e.brain.notify_hurt(_player.global_position, 1.0)   # no camping: idle enemies get pulled in
	if kills >= _quota and alive == 0:
		_clear_wave()
		return
	# Replace actors lost without a kill event so an empty room cannot strand the wave.
	if kills + alive >= _quota:
		return
	_spawn_timer -= dt
	if alive < MAX_ALIVE and _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_RETRY
		if _try_spawn():
			_spawn_timer = OPENING_INTERVAL if alive < 2 else REINFORCEMENT_INTERVAL

func _try_spawn() -> bool:
	var spots := get_tree().get_nodes_in_group(&"enemy_spawn")
	spots.shuffle()
	for s in spots:
		if _spot_ok(s as Node3D):
			arena.room_number = 1 + (wave - 1) / 2   # enemy mix ramps every two waves
			arena.spawn_at(s as Node3D, _rng.randf() < 0.4)
			return true
	return false

const HEALTH_DROP := preload("res://game/combat/health_drop.gd")
func _on_killed(target: Node, _info: Dictionary) -> void:
	HEALTH_DROP.on_killed(get_tree(), target, _info)
	if state == State.FIGHT and target != null and target.is_in_group(&"enemy"):
		kills += 1

func _clear_wave() -> void:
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
	var h = _player.get("health")
	if h != null and h.damageable != null:
		var dmg: Damageable = h.damageable
		dmg.max_health = 100.0 + mods.max_health_bonus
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
	var cam := _player.get_node_or_null("CameraRig/Camera3D") as Camera3D
	var fwd: Vector3 = -cam.global_basis.z if cam != null else -_player.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(_player.global_position + Vector3(0, 1.6, 0), spot.global_position + Vector3(0, 1.6, 0), 1)
	var clear := arena.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return EnemyArena.spawn_allowed(_player.global_position, fwd, spot.global_position, clear, MIN_SPAWN_DIST)
