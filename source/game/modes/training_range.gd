class_name TrainingRange
extends Node3D
## Aim trainer layer for the training room: add as a child of the room (`add_child(TrainingRange.new())`). It frees the fixed
## "Dummy*" siblings and spawns TargetDummies at random, collision-free spots each reset: a mix of static and moving
## (strafe, ADAD, hop, near/far). Targets are present from the start (no lash needed). Stats for the HUD:
##   signal stats_changed(stats: Dictionary)   and   stats() -> {score, kills, headshots, shots, hits, accuracy 0..1, time, streak, best_streak}
## F6 (or `reset_round()`) re-randomizes everything and zeroes the stats. Respawned (killed) targets move to a new spot.

signal stats_changed(stats: Dictionary)

const DUMMY := preload("res://game/world/dummy.tscn")
const COUNT := 8
const MOVING_SHARE := 0.6
const AREA := Rect2(-16.0, -17.0, 32.0, 24.0)    ## x, z, w, h of the training floor usable for targets
const FIRING_LINE := Vector3(0, 1.65, 15)

var score := 0
var kills := 0
var headshots := 0
var shots := 0
var hits := 0
var streak := 0
var best_streak := 0
var time := 0.0
var targets: Array[TargetDummy] = []
var rng := RandomNumberGenerator.new()
var seed_override := -1
var _awaiting_hit := false
var _lanes := {}   ## TargetDummy -> reserved swept floor area
var _movers := {}   ## TargetDummy -> DummyMover

static func accuracy_of(h: int, s: int) -> float:
	return 0.0 if s <= 0 else clampf(float(h) / float(s), 0.0, 1.0)

## Points of one kill: base 100, +50 headshot, +60% per 3 m/s of target speed; pure.
static func kill_points(headshot: bool, target_speed: float) -> int:
	return roundi((100.0 + (50.0 if headshot else 0.0)) * (1.0 + 0.6 * target_speed / 3.0))

## Pattern plan for n targets: first the static ones, then each moving kind in turn (pure, deterministic).
static func plan(n: int, moving_share: float) -> Array:
	var moving := clampi(roundi(n * moving_share), 0, n)
	var out: Array = []
	for i in n - moving:
		out.append(DummyMover.Pattern.STATIC)
	var kinds := [DummyMover.Pattern.STRAFE, DummyMover.Pattern.ADAD, DummyMover.Pattern.VERTICAL, DummyMover.Pattern.DISTANCE]
	for i in moving:
		out.append(kinds[i % kinds.size()])
	return out

func _ready() -> void:
	for c in get_parent().get_children():
		if c is TargetDummy and String(c.name).begins_with("Dummy"):
			c.queue_free()
	var ev := _events()
	ev.shot_fired.connect(_on_shot)
	ev.hit.connect(_on_hit)
	ev.killed.connect(_on_killed)
	_spawn_all.call_deferred()

func stats() -> Dictionary:
	return {"score": score, "kills": kills, "headshots": headshots, "shots": shots, "hits": hits,
		"accuracy": accuracy_of(hits, shots), "time": time, "streak": streak, "best_streak": best_streak}

func reset_round() -> void:
	score = 0
	kills = 0
	headshots = 0
	shots = 0
	_awaiting_hit = false
	hits = 0
	streak = 0
	best_streak = 0
	time = 0.0
	_spawn_all()
	stats_changed.emit(stats())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6:
		reset_round()

func _process(dt: float) -> void:
	time += dt

func _spawn_all() -> void:
	for d in targets:
		if is_instance_valid(d):
			d.queue_free()
	targets.clear()
	_movers.clear()
	_lanes.clear()
	rng.seed = seed_override if seed_override >= 0 else int(Time.get_ticks_usec())
	var pl := plan(COUNT, MOVING_SHARE)
	while not pl.is_empty():
		var p := int(pl.pop_at(rng.randi_range(0, pl.size() - 1)))
		var d := DUMMY.instantiate() as TargetDummy
		d.name = "Target%d" % targets.size()
		get_parent().add_child(d)
		targets.append(d)
		d.respawned.connect(_place.bind(d, p))
		_place(d, p)

# Check the entire travel corridor, including the space between endpoints.
func _place(d: TargetDummy, p: int) -> void:
	var space := get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1 | 4
	query.shape = shape
	var axis := Vector3.FORWARD if p == DummyMover.Pattern.DISTANCE else Vector3.RIGHT
	var moving := p not in [DummyMover.Pattern.STATIC, DummyMover.Pattern.VERTICAL]
	for attempt in 96:
		var c := Vector3(rng.randf_range(AREA.position.x, AREA.end.x), 0.0, rng.randf_range(AREA.position.y, AREA.end.y))
		var amp := rng.randf_range(1.6, 3.8) if moving else 0.0
		var size := Vector3(1.1, 3.3 if p == DummyMover.Pattern.VERTICAL else 1.95, 1.1) + axis.abs() * amp * 2.0
		var lane := AABB(c - Vector3(size.x, 0, size.z) * 0.5, size)
		if lane.position.z < -18.5 or lane.end.z > 8.5 or _occupied(d, lane):
			continue
		shape.size = size
		query.transform.origin = lane.get_center() + Vector3.UP * 0.04
		if not space.intersect_shape(query, 1).is_empty():
			continue
		if attempt < 48 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(FIRING_LINE, c + Vector3.UP * 1.2, 1)).is_empty():
			continue
		if _movers.has(d):
			(_movers[d] as DummyMover).free()
		_lanes[d] = lane
		d.global_position = c
		d.rotation.y = atan2(-c.x, FIRING_LINE.z - c.z)
		d.set("_home", d.transform)
		if p == DummyMover.Pattern.VERTICAL:
			d.add_lift(c.y)
		var m := DummyMover.new()
		m.name = "Mover"
		d.add_child(m)
		m.configure(d, p, c, axis, amp, rng.randf_range(2.0, 4.5), rng.randi())
		d.global_position = c + m._current_offset()
		d.reset_physics_interpolation()
		_movers[d] = m
		return
	# Retain a previous reservation on respawn. A new target can retry after physics settles.
	if not _movers.has(d):
		d.visible = false
		d._set_standing(false)
		get_tree().create_timer(0.25).timeout.connect(_retry.bind(d, p))

func _retry(d: TargetDummy, p: int) -> void:
	if not is_instance_valid(d) or not targets.has(d):
		return
	d.visible = true
	d._set_standing(true)
	_place(d, p)

func _occupied(d: TargetDummy, lane: AABB) -> bool:
	for other in _lanes:
		if other != d and lane.intersects(_lanes[other]):
			return true
	return false

# ---------------------------------------------------------------- stats

func _on_shot(_w: Resource) -> void:
	shots += 1
	_awaiting_hit = true
	_finish_shot.call_deferred(shots)
	stats_changed.emit(stats())

# WeaponHolder fires its signal before resolving the pellet rays on this tick.
func _finish_shot(n: int) -> void:
	if n == shots and _awaiting_hit:
		_awaiting_hit = false
		streak = 0
		stats_changed.emit(stats())

func _is_target(n: Node) -> bool:
	return n is TargetDummy and targets.has(n)

func _on_hit(target: Node, info: Dictionary) -> void:
	if not _awaiting_hit or not _is_target(target) or not info.get("player_shot", false):
		return
	_awaiting_hit = false   # A shotgun blast can hit multiple zones or targets.
	hits += 1
	stats_changed.emit(stats())

func _on_killed(target: Node, info: Dictionary) -> void:
	if not _is_target(target):
		return
	var head: bool = info.get("zone", WeaponDef.Zone.BODY) == WeaponDef.Zone.HEAD
	var m: DummyMover = _movers.get(target)
	var spd := 0.0
	if m != null and m.is_moving_pattern():
		spd = m.speed
	kills += 1
	headshots += 1 if head else 0
	streak += 1
	best_streak = maxi(best_streak, streak)
	score += kill_points(head, spd)
	stats_changed.emit(stats())

func _events() -> Node:
	return get_node("/root/Events")
