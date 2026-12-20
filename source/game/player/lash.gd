class_name Lash
extends Node
## Hook pull. Finds a Launchable / lashable prop in a forgiving cone (~4 deg, 35 m, line of sight), yanks it along an arc
## toward a point ~3 m in front of the camera. On arrival it is NOT stopped: it keeps flying along the pull direction at a
## capped carry speed in target-local slow motion (LocalTime ~0.2 for ~1.6 s), so stepping aside lets it sail past.
## The slow motion ends early once it passes the player (anti-abuse); when it ends, the full real-time yank velocity is
## restored (HOOK-2: never bled by the slow-mo), so a side-stepped target flies on far behind. World time is untouched.
## Several lashes can be active at once; a target can be re-yanked up to lash_max_per_flight times per flight.
## Numbers: CombatTuning.

signal lashed(target: Node3D)
signal missed

var player: CharacterBody3D
var camera: Camera3D
var tuning: CombatTuning
var cooldown := 0.0
var active: Array = []   ## {target, t, pull, held, dest, forward, beam, yank (true arrival velocity)}
var _flights := {}       ## target instance id -> lashes since it last stood (anti-abuse)

const RUN_MODS := preload("res://game/modes/run_modifiers.gd")
const ARRIVAL_GRACE := 0.06
func _m() -> RefCounted:
	return RUN_MODS.of(get_tree())

func _t() -> CombatTuning:
	if tuning == null:
		tuning = load("res://game/data/default_combat.tres")
	return tuning

func _physics_process(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	_forget_recovered()
	for e in active.duplicate():
		e["t"] += dt
		var tgt: Variant = e["target"]
		if not is_instance_valid(tgt) or not tgt.is_inside_tree() or not live_target(tgt):
			_end(e)
			continue
		if e["t"] >= e["pull"] and not e["held"]:
			# Drag can leave long pulls short. Allow up to 60 ms to enter the hold zone.
			if e["t"] < e["pull"] + ARRIVAL_GRACE:
				var remaining := Launch.point_of(tgt) - Vector3(e["dest"])
				if remaining.dot(e["forward"]) > 0.3:
					continue
			e["held"] = true
			e["yank"] = Launch.lash_velocity(tgt)
			if tgt is Rifleman:
				tgt.physical.end_reel()
			e["until"] = e["t"] + _t().lash_hold_time * _m().slowmo_window_mult
			Launch.suspend(tgt, _t().lash_hold_time * _m().slowmo_window_mult)
		if e["t"] >= e["pull"] + 0.15:
			_finish_beam(e)
		if e["held"]:
			# Anti-abuse + momentum: once it reaches the player it leaves the slow motion and flies on at full speed.
			if Launch.passed_player(Launch.point_of(tgt), camera.global_position, e["forward"], _t().lash_pass_margin):
				_release(e)
				Launch.clear_slowmo(tgt, &"suspend")
				_end(e)
			elif e["t"] >= e["until"]:
				_release(e)
				_end(e)

## Slow motion over: the full real-time yank momentum comes back (it is never bled while slowed), so a side-stepped
## target sails on past the player and lands far behind. Skipped when a kick (or a newer lash) relaunched the target.
func _release(e: Dictionary) -> void:
	var tgt: Node3D = e["target"]
	if not is_instance_valid(tgt) or not Launch.is_launched(tgt):
		return
	Launch.restore_motion(tgt, e["yank"])

func is_pulling(target: Node3D, include_hold := false) -> bool:
	for e in active:
		if e["target"] == target and (include_hold or not e["held"]):
			return true
	return false

## Only an actual approaching pull may meet a kick pressed before contact.
func arriving(window: float) -> Node3D:
	for e in active:
		if not e["held"] and e["pull"] - e["t"] <= window and is_instance_valid(e["target"]):
			return e["target"]
	return null

## A new launch supersedes any pending arrival, even on the last pull tick.
func cancel_pull(target: Node3D) -> void:
	for e in active:
		if e["target"] == target:
			# Preserve a brief overlap for the next impulse. Never carry the
			# cable's world velocity over a kick, slide or second launch.
			if target is Rifleman and target.local_time.is_slowed() and _t().lash_pull_time_min > 0.0:
				target.local_time.push(&"lash_follow", target.local_time.target_scale(), _t().lash_pull_time_min)
			_end(e)
			return

func rebase(shift: Vector3) -> void:
	for e in active:
		e["dest"] -= shift
	for beam in get_children():
		if beam is LashBeam:
			beam.end_point -= shift
			beam.rebase(shift)

## The player disables this node on death, including hooks already reeling in.
func interrupt() -> void:
	for e in active:
		var target: Variant = e["target"]
		if is_instance_valid(target) and target is Rifleman:
			target.physical.end_reel()
		if e["held"] and is_instance_valid(target) and live_target(target):
			_release(e)
			Launch.clear_slowmo(target, &"suspend")
	active.clear()
	_flights.clear()
	for beam in get_children():
		if beam is LashBeam:
			beam.queue_free()

func _finish_beam(e: Dictionary) -> void:
	if is_instance_valid(e["beam"]):
		(e["beam"] as LashBeam).finish()
	e["beam"] = null

func _end(e: Dictionary) -> void:
	var target: Variant = e["target"]
	if is_instance_valid(target) and target is Rifleman:
		target.physical.end_reel()
	_finish_beam(e)
	active.erase(e)

## Targets back on their feet (or gone) may be lashed again.
func _forget_recovered() -> void:
	for id in _flights.keys():
		var n := instance_from_id(id) as Node
		if n == null or not Launch.is_launched(n):
			_flights.erase(id)

static func live_target(n: Node) -> bool:
	if n.is_queued_for_deletion() or (n is LashableProp and n.broken):
		return false
	var health: Variant = n.get("damageable")
	return not health is Damageable or health.alive

## Anti-abuse: false once a target was lashed lash_max_per_flight times without standing up in between.
func can_lash(n: Node) -> bool:
	if not live_target(n):
		return false
	return int(_flights.get(n.get_instance_id(), 0)) < _t().lash_max_per_flight or not Launch.is_launched(n)

## Best target in the aim cone with line of sight, or null.
func find_target(origin: Vector3, fwd: Vector3, cone := INF) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var space := player.get_world_3d().direct_space_state
	for n in Launch.targets(get_tree()):
		if not can_lash(n):
			continue
		var p := Launch.point_of(n)
		var dist := origin.distance_to(p)
		if dist > _t().lash_range * _m().lash_range_mult or dist < 0.8:
			continue
		var err := Launch.aim_error_deg(origin, fwd, p, Launch.radius_of(n))
		if err > minf(cone, _t().lash_cone_deg):
			continue
		var score := err + dist * 0.02
		if score >= best_score:
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, p, 1)
		if n is CollisionObject3D:
			q.exclude = [(n as CollisionObject3D).get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		best = n
		best_score = score
	return best

## A target in cooldown still consumes this press so it cannot attach to the wall behind it.
func try_pull() -> bool:
	var target := find_target(camera.global_position, -camera.global_basis.z, 1.5)
	if target == null:
		return false
	try_fire(target)
	return true

func try_fire(tgt: Node3D = null) -> bool:
	if cooldown > 0.0 or (tgt != null and not can_lash(tgt)):
		return false
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	if tgt == null:
		tgt = find_target(origin, fwd)
	if tgt == null:
		cooldown = _t().lash_miss_cooldown
		var b := _beam(null)
		b.end_point = origin + fwd * 14.0
		b.finish()
		missed.emit()
		return false
	cooldown = _t().lash_cooldown * _m().lash_cooldown_mult
	var id := tgt.get_instance_id()
	_flights[id] = (int(_flights.get(id, 0)) if Launch.is_launched(tgt) else 0) + 1
	var from := Launch.point_of(tgt)
	# At arm's length the ordinary 3 m catch point would push the target away.
	var ahead := minf(_t().lash_pull_ahead, maxf(_t().lash_pass_margin + 0.2, (from - origin).dot(fwd) - 0.3))
	var dest := origin + fwd * ahead + Vector3(0, -0.15, 0)
	dest.y = maxf(dest.y, minf(from.y, origin.y - 0.15))
	var pull := clampf(origin.distance_to(from) / _t().lash_pull_speed, _t().lash_pull_time_min, _t().lash_pull_time_max)
	var g := Launch.effective_gravity(tgt, _t().ragdoll_gravity)
	var vel := Launch.arc_velocity(from, dest, pull, g)
	var airborne: bool = tgt is Rifleman and (Launch.is_launched(tgt) or not tgt.is_on_floor() or tgt.local_time.is_slowed())
	Launch.launch(tgt, vel, {"tags": Launch.merge_tags(["lash"], Launch.player_tags(player)), "source": "lash"})
	if airborne and tgt is Rifleman:
		tgt.physical.begin_reel(vel, tgt.config.lash_hold_scale, pull + ARRIVAL_GRACE + tgt.local_time.ease_time)
	active.append({"target": tgt, "t": 0.0, "pull": pull, "held": false, "dest": dest, "forward": fwd, "beam": _beam(tgt)})
	Sfx.play_or(&"lash_fire", &"grapple_fire", 0.06, 2.0)
	lashed.emit(tgt)
	return true

func _beam(tgt: Node3D) -> LashBeam:
	var b := LashBeam.new()
	b.camera = camera
	b.target = tgt
	add_child(b)
	return b
