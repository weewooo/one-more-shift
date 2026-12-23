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
var magnet: HazardMagnet
var punch: CombatPunch
var past_view := Callable()   ## (on: bool) set by the net layer: pick targets where a remote player saw them
var _held_input := false
var _press_age := 99.0   ## s since the hook key went down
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
	_watch_release(dt)
	for e in active.duplicate():
		e["t"] += dt
		var tgt: Variant = e["target"]
		if not is_instance_valid(tgt) or not tgt.is_inside_tree() or not live_target(tgt):
			_end(e)
			continue
		if e.get("line", false):
			_swing(e, dt)
			continue
		if e.get("press", false) and _held_input and _press_age >= _t().lash_tap_time and _can_hang(tgt):
			_begin_line(e)
			continue
		if e.get("caught", false):
			# This pull ends in a hazard. The rope only has to show who is reeling.
			if e["t"] >= e["pull"] or (e["t"] > 0.05 and not magnet.is_steering(tgt)):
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

## The enemy hanging in slow motion in front of the player, or null.
func held_target() -> Node3D:
	for e in active:
		if e["held"] and is_instance_valid(e["target"]) and live_target(e["target"]) and HazardMagnet.steers(e["target"]):
			return e["target"]
	return null

## Hazard under the crosshair that a held enemy would reach. {} when there is none.
func sling_plan() -> Dictionary:
	var n := held_target()
	if n == null or magnet == null:
		return {}
	var fwd := -camera.global_basis.z
	return magnet.find(n, fwd * _t().sling_speed * CombatRules.current().sling_speed_mult, &"sling", camera.global_position, fwd)

## Pressing the hook key again while a tapped enemy still floats in front of the player throws him into the hazard under
## the crosshair. Without such a hazard nothing happens and he keeps drifting.
func try_sling() -> bool:
	var found := sling_plan()
	if found.is_empty():
		return false
	var n := held_target()
	Launch.launch(n, found["velocity"], {"tags": Launch.merge_tags(["lash", "sling"], Launch.player_tags(player)), "source": "sling"})
	magnet.track(n, found)
	Launch.slowmo(n, &"sling", _t().sling_slow_scale, _t().sling_slow_time)
	if punch != null:
		punch.sling()
	return true

## Tap or hold is decided by time alone. A release before lash_tap_time leaves the ordinary pull untouched.
func _watch_release(dt: float) -> void:
	var down := InputSource.cmd_of(player).held(InputCmd.B.GRAPPLE)
	_press_age = _press_age + dt if down and _held_input else (0.0 if down else 99.0)
	if _held_input and not down:
		for e in active.duplicate():
			if e.get("line", false):
				_throw_line(e)
			e["press"] = false
	_held_input = down

# ---------------------------------------------------------------- on the line (key held)

func hanging() -> Node3D:
	for e in active:
		if e.get("line", false) and is_instance_valid(e["target"]):
			return e["target"]
	return null

func _can_hang(n: Node3D) -> bool:
	var rules := CombatRules.current()
	return HazardMagnet.steers(n) and (rules.strong_can_hang or not rules.is_strong(n))

func _begin_line(e: Dictionary) -> void:
	var n: Node3D = e["target"]
	if magnet != null:
		magnet.forget(n)
	if n is Rifleman:
		n.physical.end_reel()
	for id: StringName in [&"suspend", &"sling", &"lash_follow", &"kick"]:
		Launch.clear_slowmo(n, id)
	Launch.slowmo(n, &"line", _t().line_clock, 0.0)
	e.merge({"line": true, "held": true, "caught": false, "hung": 0.0, "blocked": 0.0}, true)

## Where he should hang: in front of the eye along the aim, closer when a wall is in the way.
func _line_goal() -> Vector3:
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	var want := _t().line_distance
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + fwd * (want + 0.7), 1))
	if not hit.is_empty():
		want = maxf(1.3, origin.distance_to(hit["position"]) - 0.7)
	return origin + fwd * want + Vector3.DOWN * _t().line_side_drop

## Velocity of a body on the line: pulled toward the goal, but it needs time to change its mind. Pure.
static func line_velocity(v: Vector3, offset: Vector3, carried: Vector3, t: CombatTuning, dt: float) -> Vector3:
	var top := t.line_swing_speed if offset.length() < 2.5 else t.line_reel_speed
	var want := (offset * t.line_stiffness).limit_length(top) + carried
	return v.lerp(want, 1.0 - exp(-t.line_response * (1.0 if offset.length() < 2.5 else 2.0) * dt))

func _swing(e: Dictionary, dt: float) -> void:
	var n: Node3D = e["target"]
	e["hung"] += dt
	if not Launch.is_launched(n):
		_end(e)
		return
	var at := Launch.point_of(n)
	var eye := camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(eye, at, 1)
	e["blocked"] = 0.0 if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else e["blocked"] + dt
	if e["blocked"] > _t().line_block_time:
		_end(e)   # the edge of a wall cuts the line, he drops where he is
		return
	if e["hung"] >= CombatRules.current().sling_hold_time:
		_throw_line(e)
		return
	var clock: Variant = n.get("local_time")
	var own: float = clock.scale if clock is LocalTime else 1.0
	var v := Launch.body_velocity(n)
	# The line works in world seconds. His own clock only slows the limbs.
	var next := line_velocity(v * own, _line_goal() - at, player.velocity * 0.9, _t(), dt) / maxf(own, 0.05)
	var gravity := Launch.effective_gravity(n, _t().ragdoll_gravity)
	Launch.add_velocity(n, next - v + Vector3.UP * gravity * own * dt)
	if n is Rifleman:
		n.physical.grounded = 0.0
		n.physical.age = minf(n.physical.age, 1.0)

## Direction of a throw from `from` so that it meets the crosshair, with the drop taken into account.
func throw_velocity(n: Node3D, swing := Vector3.ZERO) -> Vector3:
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	var from := Launch.point_of(n)
	var reach := _t().sling_aim_range
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + fwd * reach, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	var goal: Vector3 = hit["position"] if not hit.is_empty() else origin + fwd * reach
	var offset := goal - from
	if offset.dot(fwd) < 0.5:
		offset = fwd * reach
	var speed := _t().sling_speed * CombatRules.current().sling_speed_mult
	var time := offset.length() / speed
	var lift := Vector3.UP * (0.5 * Launch.effective_gravity(n, _t().ragdoll_gravity) * time * time)
	var side := (swing - fwd * swing.dot(fwd)) * _t().sling_carry
	return (offset + lift).normalized() * speed + Vector3(side.x, maxf(side.y, 0.0) * 0.3, side.z)

func _toward(n: Node3D, goal: Vector3, speed: float) -> Vector3:
	var offset := goal - Launch.point_of(n)
	var time := offset.length() / maxf(speed, 1.0)
	return (offset + Vector3.UP * (0.5 * Launch.effective_gravity(n, _t().ragdoll_gravity) * time * time)).normalized() * speed

## Another enemy close to the crosshair: the throw goes at him.
func _throw_target(n: Node3D, fwd: Vector3) -> Node3D:
	var amount := HookAssist.strength(InputSource.cmd_of(player).assist)
	if amount <= 0.0:
		return null
	var origin := camera.global_position
	var out: Node3D = null
	var least := INF
	for other in Launch.targets(get_tree()):
		if other == n or not HazardMagnet.steers(other) or not live_target(other):
			continue
		var point := Launch.point_of(other)
		var dist := origin.distance_to(point)
		var miss := Launch.aim_error_deg(origin, fwd, point, Launch.radius_of(other))
		if dist > _t().sling_range or miss > HookAssist.cone(dist, _t().sling_range, amount, _t()) or miss >= least:
			continue
		if player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, point, 1)).is_empty():
			out = other
			least = miss
	return out

func _throw_line(e: Dictionary) -> void:
	var n: Node3D = e["target"]
	if not is_instance_valid(n) or not live_target(n):
		_end(e)
		return
	var fwd := -camera.global_basis.z
	var vel := throw_velocity(n, Launch.body_velocity(n))
	var found := magnet.find(n, fwd * vel.length(), &"sling", camera.global_position, fwd) if magnet != null else {}
	if found.is_empty():
		var other := _throw_target(n, fwd)
		if other != null:
			vel = _toward(n, Launch.point_of(other), vel.length())
	_end(e)
	cooldown = CombatRules.current().sling_cooldown * _m().lash_cooldown_mult
	Launch.launch(n, found.get("velocity", vel), {"tags": Launch.merge_tags(["lash", "sling"], Launch.player_tags(player)), "source": "sling"})
	if magnet != null:
		magnet.track(n, found)
	Launch.slowmo(n, &"sling", _t().sling_slow_scale, _t().sling_slow_time)
	if punch != null:
		punch.sling()

## Pull path from `from` to the catch point in front of the camera.
func _pull_dest(from: Vector3, origin: Vector3, fwd: Vector3) -> Vector3:
	# At arm's length the ordinary 3 m catch point would push the target away.
	var ahead := minf(_t().lash_pull_ahead, maxf(_t().lash_pass_margin + 0.2, (from - origin).dot(fwd) - 0.3))
	var dest := origin + fwd * ahead + Vector3(0, -0.15, 0)
	dest.y = maxf(dest.y, minf(from.y, origin.y - 0.15))
	return dest

## Hazard beside the pull path that would swallow `n`.
func _pull_catch(n: Node3D, dest: Vector3) -> Dictionary:
	if magnet == null:
		return {}
	var from := Launch.point_of(n)
	var path := dest - from
	return magnet.find(n, path.normalized() * _t().magnet_pull_speed, &"pull", from, path, dest)

func pull_preview() -> Dictionary:
	if cooldown > 0.0:
		return {}
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	var choice := choose()
	var n: Node3D = choice.get("target")
	return _pull_catch(n, _pull_dest(Launch.point_of(n), origin, fwd)) if n != null else {}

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
		if e.get("line", false) and is_instance_valid(target):
			Launch.clear_slowmo(target, &"line")
		elif e["held"] and is_instance_valid(target) and live_target(target):
			_release(e)
			Launch.clear_slowmo(target, &"suspend")
	active.clear()
	_flights.clear()
	_held_input = false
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
	if is_instance_valid(target) and e.get("line", false):
		Launch.clear_slowmo(target, &"line")
		e["line"] = false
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
	if try_sling():
		return true
	if past_view.is_valid():
		past_view.call(true)
	var found := choose()
	if past_view.is_valid():
		past_view.call(false)
	if found.is_empty():
		return false
	match found["kind"]:
		HookAssist.Kind.ENEMY:
			try_fire(found["target"])
			return true
		HookAssist.Kind.HAZARD:
			_trigger(found)
			return true
		HookAssist.Kind.PART:
			_rip(found["part"])
			return true
	return false

const EXACT := 1.5   ## deg of the plain aim, without any assist

## What a press would grab now: an enemy, a loose prop or a point for the rope.
func choose() -> Dictionary:
	if not CombatRules.current().hook:
		return {}
	var amount := HookAssist.strength(InputSource.cmd_of(player).assist)
	var rope: Grapple = player.get("grapple")
	var enemy := HookAssist.target(player, self, camera.global_position, -camera.global_basis.z, rope.trail(), amount, EXACT)
	if not enemy.is_empty() and not enemy["direct"] and cooldown > 0.0:
		enemy = {}   # a near miss must not swallow the press while the hook is not ready for enemies
	var part := HookAssist.part(player, self, camera.global_position, -camera.global_basis.z, rope.trail(), amount, EXACT)
	if not part.is_empty() and enemy.get("target") == (part["part"] as RipPart).bearer:
		enemy = {}   # aiming at the front of the bearer means what he holds in front of him
	return HookAssist.best([part, enemy, _hook_hazard(amount), rope.choose()].filter(func(o: Dictionary) -> bool: return not o.is_empty()))

## The part flies to a point just in front of the player and drops there. The bearer reacts to RipPart.ripped.
func _rip(part: RipPart) -> void:
	if cooldown > 0.0:
		return
	var origin := camera.global_position
	var from := part.hook_point()
	var level := HazardMagnet.flat(from - origin)
	var dest := player.global_position + Vector3.UP * 0.7 + level * minf(_t().rip_short, origin.distance_to(from) * 0.5)
	var time := maxf(0.15, from.distance_to(dest) / _t().rip_speed)
	var info := {"source": "lash", "point": from, "dir": -level, "tags": Launch.merge_tags(["lash"], Launch.player_tags(player)),
		"time": time, "velocity": Launch.arc_velocity(from, dest, time, Launch.gravity() * _t().ragdoll_gravity)}
	var prop := part.rip(info)
	if prop == null:
		return
	cooldown = _t().lash_cooldown * _m().lash_cooldown_mult
	var b := _beam(prop)
	get_tree().create_timer(minf(time, _t().rip_beam_time)).timeout.connect(b.finish)   # a beam that is gone by then simply drops the connection
	if player.get("net_role") != 2:
		Sfx.play_or(&"lash_fire", &"grapple_fire", 0.06, 2.0)
	if punch != null:
		punch.rip(from, -level)

## Hooking the hazard itself: `hook_trigger(info: Dictionary) -> bool` on the collider or its parent (optional). A hanging
## load that waits for a shot on its pin is released the same way. Doors and barrels are ordinary lashable props.
func _hooked(collider: Object) -> Node3D:
	var n := collider as Node
	for i in 2:
		if n is Node3D and (n.has_method("hook_trigger") or (n.has_method("apply_hit") and n.get("triggered") == false)):
			return n
		n = n.get_parent() if n != null else null
	return null

## Hookable hazard at or just beside the crosshair, found with rays, so nothing behind a wall counts.
func _hook_hazard(amount: float) -> Dictionary:
	var origin := camera.global_position
	var view := camera.global_basis
	var space := player.get_world_3d().direct_space_state
	var reach := _t().lash_range * float(_m().lash_range_mult)
	var tight := _t().hook_trigger_cone
	var wide := maxf(tight, HookAssist.cone(reach * 0.4, reach, amount, _t()))
	for k in 17:
		# Straight first, then a tight ring, then the assist ring.
		var ring := 0.0 if k == 0 else (tight if k < 9 else wide)
		var spin := k * TAU / 8.0
		var out := deg_to_rad(ring)
		var dir := (view * Vector3(sin(out) * cos(spin), sin(out) * sin(spin), -cos(out))).normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + dir * reach, 1))
		var trap := _hooked(hit.get("collider"))
		if trap != null:
			return {"kind": HookAssist.Kind.HAZARD, "trap": trap, "point": hit["position"], "normal": hit["normal"], "dir": dir, "direct": k == 0,
				"score": -10.0 if k == 0 else ring / wide * 0.6 + _t().assist_anchor_bias}
	return {}

func _trigger(found: Dictionary) -> void:
	if cooldown > 0.0:
		return
	var trap: Node3D = found["trap"]
	var info := {"source": "lash", "player_shot": true, "point": found["point"], "normal": found["normal"], "dir": found["dir"], "tags": ["lash"]}
	var done := bool(trap.call("hook_trigger", info)) if trap.has_method("hook_trigger") else false
	if not done and trap.has_method("apply_hit") and trap.get("triggered") == false:
		trap.call("apply_hit", 1.0, info)
		done = trap.get("triggered") == true
	if not done:
		return
	cooldown = _t().lash_cooldown * _m().lash_cooldown_mult
	var b := _beam(null)
	b.end_point = found["point"]
	get_tree().create_timer(0.2).timeout.connect(b.finish)   # a beam that is gone by then simply drops the connection
	if punch != null:
		punch.sling()

func try_fire(tgt: Node3D = null) -> bool:
	if not CombatRules.current().hook or cooldown > 0.0 or (tgt != null and not can_lash(tgt)):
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
	var dest := _pull_dest(from, origin, fwd)
	var found := _pull_catch(tgt, dest)
	var pull := clampf(origin.distance_to(from) / _t().lash_pull_speed, _t().lash_pull_time_min, _t().lash_pull_time_max)
	var g := Launch.effective_gravity(tgt, _t().ragdoll_gravity)
	var vel: Vector3 = found.get("velocity", Launch.arc_velocity(from, dest, pull, g))
	var airborne: bool = tgt is Rifleman and (Launch.is_launched(tgt) or not tgt.is_on_floor() or tgt.local_time.is_slowed())
	Launch.launch(tgt, vel, {"tags": Launch.merge_tags(["lash"], Launch.player_tags(player)), "source": "lash"})
	if not found.is_empty():
		magnet.track(tgt, found)
		Launch.slowmo(tgt, &"sling", _t().sling_slow_scale, _t().sling_slow_time)
		pull = from.distance_to(found["point"]) / _t().magnet_pull_speed + _t().sling_slow_time
	elif airborne and tgt is Rifleman:
		tgt.physical.begin_reel(vel, tgt.config.lash_hold_scale, pull + ARRIVAL_GRACE + tgt.local_time.ease_time)
	active.append({"target": tgt, "t": 0.0, "pull": pull, "held": false, "dest": dest, "forward": fwd, "beam": _beam(tgt), "caught": not found.is_empty(), "press": InputSource.cmd_of(player).held(InputCmd.B.GRAPPLE)})
	if player.get("net_role") != 2:
		Sfx.play_or(&"lash_fire", &"grapple_fire", 0.06, 2.0)
	lashed.emit(tgt)
	return true

func _beam(tgt: Node3D) -> LashBeam:
	var b := LashBeam.new()
	b.camera = camera
	b.target = tgt
	add_child(b)
	return b
