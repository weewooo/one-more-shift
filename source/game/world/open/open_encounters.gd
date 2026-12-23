class_name OpenEncounters
extends Node
## Simple encounters for the open world (W-CORE): one squad per armed sector, posted at the sector's recipe posts while the
## sector is 1 to 2 sectors away, never closer than MIN_DIST and never in view. Kinds and escalation come from the existing
## EncounterPlan; "depth" is the number of sectors the player has entered. Enemies live under the sector, so they leave
## with it and move with origin rebasing.
## Hooks for the encounter director that replaces this: SectorStreamer.posts(key), record(key).cleared, WorldPlan.masts().

const RIFLEMAN := preload("res://game/enemies/rifleman.tscn")
const DIFFICULTY := preload("res://game/settings/difficulty.gd")
const MIN_DIST := 45.0
const TICK := 0.15
const SECTORS_PER_HALL := 4
const MAX_LIVE := 24
## Share of sectors that carry a fight, by density wave.
const ARMED := {&"open": 0.4, &"dense": 0.65, &"landmark": 0.9}

@export var budget := 10
@export var enabled := true
var world: SectorStreamer
var squads := {}                ## Vector2i -> {container, plan, spawned, want, kills, used}
var total_spawned := 0
var min_spawn_dist := INF       ## smallest player distance at any spawn (test evidence)
var entered := {}               ## sectors the player has been in
var _hall := 1
var _t := 0.0
var _body := CapsuleShape3D.new()

func hall_index() -> int:
	return _hall

func tier() -> int:
	return EncounterPlan.tier_for(_hall)

func depth() -> int:
	return maxi(entered.size() - 1, 0)

func _ready() -> void:
	_body.height = 1.75
	_body.radius = 0.3
	Events.killed.connect(_on_killed)
	world.player_entered_sector.connect(_on_entered)
	world.sector_released.connect(_on_released)
	_prewarm()

func _on_entered(key: Vector2i) -> void:
	entered[key] = true
	var hall := 1 + depth() / SECTORS_PER_HALL
	if hall != _hall:
		_hall = hall
		Events.encounter_tier_changed.emit(hall, EncounterPlan.tier_for(hall))

func alive_count() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and not e.is_dead():
			n += 1
	return n

## Deterministic: does this sector carry a squad at all?
func armed(key: Vector2i) -> bool:
	var chance: float = ARMED.get(world.plan.sector_role(key.x, key.y), 0.5)
	return world.plan.hf(key.x, key.y, 811) < chance

func _physics_process(dt: float) -> void:
	if not enabled or world == null or world.plan == null or world.player == null:
		return
	_t += dt
	if _t < TICK:
		return
	_t = 0.0
	EnemyModelPool.top_up()
	var alive := alive_count()
	var cap := mini(MAX_LIVE, roundi(budget * DIFFICULTY.scale(get_tree(), &"density")))
	if alive >= cap:
		return
	var queue: Array = []
	for key: Vector2i in world.live:
		var d := SectorStreamer.ring(key, world.anchor)
		if d < 1 or d > 2 or entered.has(key) or world.record(key).cleared or not armed(key):
			continue
		if not squads.has(key):
			var node: SectorCanvas = world.live[key]
			if node.posts().is_empty():
				continue
			var container := Node3D.new()
			container.name = "Enemies"
			node.add_child(container)
			var plan := EncounterPlan.plan(world.plan.seed_, hash(key), depth(), SECTORS_PER_HALL, "", DIFFICULTY.scale(get_tree(), &"density"))
			squads[key] = {"container": container, "plan": plan, "spawned": 0, "want": mini(int(plan.want), node.posts().size()), "kills": 0, "used": {}}
		if squads[key].spawned < squads[key].want:
			queue.append(key)
	if queue.is_empty():
		return
	var pp := world.player.global_position
	queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := world.sector_origin(a).distance_squared_to(pp)
		var db := world.sector_origin(b).distance_squared_to(pp)
		return da < db if da != db else (a.x < b.x if a.x != b.x else a.y < b.y))
	for key: Vector2i in queue:
		if _fill(key):
			return                  # one spawn per tick

func _fill(key: Vector2i) -> bool:
	var sq: Dictionary = squads[key]
	var posts := world.posts(key)
	var kind: StringName = sq.plan.kinds[sq.spawned]
	var want_role := &"elevated" if kind == &"marksman" else (&"flank" if kind == &"flanker" else &"")
	var order := range(posts.size())
	var r := RandomNumberGenerator.new()
	r.seed = hash([world.plan.seed_, key, int(sq.spawned)])
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp
	if want_role != &"":
		order.sort_custom(func(a: int, b: int) -> bool: return posts[a].role == want_role and posts[b].role != want_role)
	for i: int in order:
		if sq.used.has(i):
			continue
		var pos: Vector3 = posts[i].pos
		if not _allowed(pos):
			continue
		sq.used[i] = true
		_spawn(key, sq, pos, kind, r)
		return true
	return false

## Far enough, on solid ground, body fits, and the player cannot see the spot.
func _allowed(pos: Vector3) -> bool:
	var player := world.player
	var pp := player.global_position
	if pp.distance_to(pos) < MIN_DIST:
		return false
	var space := player.get_world_3d().direct_space_state
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.4, pos - Vector3.UP * 0.4, 1))
	if floor_hit.is_empty() or floor_hit.normal.y < 0.85:
		return false
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = _body
	body.collision_mask = 1 | 8
	body.transform.origin = pos + Vector3.UP * (_body.height * 0.5 + 0.06)
	if not space.intersect_shape(body, 1).is_empty():
		return false
	var cam := player.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if cam != null:
		for probe: Vector3 in [pos + Vector3.UP * 0.35, pos + Vector3.UP, pos + Vector3.UP * 1.7]:
			if cam.is_position_in_frustum(probe) and space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, probe, 1)).is_empty():
				return false
	return true

func _spawn(key: Vector2i, sq: Dictionary, pos: Vector3, kind: StringName, r: RandomNumberGenerator) -> void:
	var plan: Dictionary = sq.plan
	var e := RIFLEMAN.instantiate() as Rifleman
	e.skin_b = kind == &"grenadier" or r.randf() < 0.4
	e.variant = kind
	e.equipment_seed = hash([world.plan.seed_, key, int(sq.spawned)])
	(sq.container as Node3D).add_child(e)
	e.global_position = pos
	e.home = pos
	e.post_at(world.player.global_position, int(sq.spawned))
	if int(sq.spawned) == int(plan.bounty_slot):
		e.set_meta(&"hot_bounty", {"hall": plan.hall, "points": plan.bounty_points})
	sq.spawned += 1
	total_spawned += 1
	min_spawn_dist = minf(min_spawn_dist, world.player.global_position.distance_to(pos))

func _on_killed(target: Node, info: Dictionary) -> void:
	if is_instance_valid(target) and target.has_meta(&"hot_bounty") and info.get("source") != "enemy":
		var b: Dictionary = target.get_meta(&"hot_bounty")
		target.remove_meta(&"hot_bounty")
		Events.encounter_bounty_killed.emit(int(b.hall), int(b.points), target)
	for key: Vector2i in squads:
		var sq: Dictionary = squads[key]
		if is_instance_valid(sq.container) and (sq.container as Node).is_ancestor_of(target):
			sq.kills += 1
			if sq.kills >= sq.want and sq.spawned >= sq.want:
				world.record(key).cleared = true       # stays cleared when the sector streams back in
			return

func _on_released(key: Vector2i, _node: SectorCanvas) -> void:
	if not squads.has(key):
		return
	var sq: Dictionary = squads[key]
	if sq.spawned > 0 and sq.kills > 0:
		world.record(key).cleared = true                 # a squad the player fought does not respawn
	var c = sq.container
	if is_instance_valid(c):
		SquadBoard._boards.erase(c.get_instance_id())
		c.get_parent().remove_child(c)
		c.free()
	squads.erase(key)

## Pays the one-off costs (model load, animation library, configs) while the world loads, not at the first fight.
func _prewarm() -> void:
	var holder := Node3D.new()
	holder.name = "PrewarmHolder"
	holder.position = Vector3(0, -900, 0)
	add_child(holder)
	for kind in [&"rifleman", &"shotgunner", &"rusher", &"heavy", &"flanker", &"marksman", &"sentinel"]:
		for skin_b in [false, true]:
			if skin_b and kind != &"rifleman":
				continue
			var e := RIFLEMAN.instantiate() as Rifleman
			e.skin_b = skin_b
			e.variant = kind
			holder.add_child(e)
			EnemyModelPool.warm(e.config.model_path)
	SquadBoard._boards.erase(holder.get_instance_id())
	remove_child(holder)
	holder.free()
	for i in 3:
		EnemyModelPool.top_up()

func _exit_tree() -> void:
	if total_spawned > 0:
		print("OPEN_ENC hall=%d spawned=%d sectors=%d" % [_hall, total_spawned, entered.size()])
	EnemyModelPool.shutdown()
