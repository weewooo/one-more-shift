class_name HazardMagnet
extends Node
## Draws a kicked, pulled or slung enemy into a nearby hazard. `find` only accepts a hazard that the capped flight really
## reaches with clear sight, so the cue never promises more than the flight keeps. `_physics_process` then steers the body:
## the velocity turns by a limited rate and never by more than the total sideways cap, position is never written.
## Hazards join through group `throw_lanes` (accepts_throw, throw_point, throw_label). Optional on a hazard:
## `magnet_radius() -> float` (m of extra aim forgiveness, default 0). Barrels count as a target away from the player.
## Runs where the hit is decided (solo or host). Numbers: CombatTuning, strength: GameSettings `hazard_magnet`.

const GROUP := &"throw_lanes"
const SETTING := &"hazard_magnet"
const STEP := 1.0 / 60.0

## Limits of one action. All angles in degrees.
class Profile:
	var cone := 0.0
	var reach := 0.0
	var lead := 0.0
	var turn := 0.0
	var yaw := 0.0
	var min_speed := 0.0

var player: CharacterBody3D
var tuning: CombatTuning
var flights: Array = []   ## {target, trap, profile, start (horizontal direction), los}

func _t() -> CombatTuning:
	if tuning == null:
		tuning = load("res://game/data/default_combat.tres")
	return tuning

func strength() -> float:
	if player != null and player.get("net_role") == 2:
		# A remote player's own setting travels in the command.
		return strength_of(InputSource.cmd_of(player).magnet, _t()) * CombatRules.current().magnet_mult
	var settings := get_node_or_null("/root/GameSettings") if is_inside_tree() else null
	var level: Variant = settings.get_value(SETTING) if settings != null else null
	return strength_of(int(level) if level != null else 2, _t()) * CombatRules.current().magnet_mult

static func strength_of(level: int, t: CombatTuning) -> float:
	return t.magnet_strength[clampi(level, 0, t.magnet_strength.size() - 1)]

## Limits for `kick`, `pull` or `sling` at a strength factor.
static func profile(action: StringName, amount: float, t: CombatTuning) -> Profile:
	var p := Profile.new()
	match action:
		&"pull":
			p.cone = t.magnet_pull_cone
			p.reach = t.lash_range
			p.lead = t.magnet_pull_lead
			p.turn = t.magnet_pull_turn
			p.yaw = t.magnet_pull_yaw
			p.min_speed = t.magnet_pull_speed
		&"sling":
			p.cone = t.sling_cone
			p.reach = t.sling_range
			p.lead = 180.0      # The player aimed at this hazard, so the throw starts straight at it.
			p.turn = t.sling_turn
			p.yaw = t.sling_yaw
			p.min_speed = t.sling_speed
		_:
			p.cone = t.magnet_kick_cone
			p.reach = t.magnet_kick_range
			p.lead = t.magnet_kick_lead
			p.turn = t.magnet_kick_turn
			p.yaw = t.magnet_kick_yaw
			p.min_speed = t.magnet_kick_speed
	p.cone *= amount
	p.turn *= amount
	if action != &"pull":
		p.reach *= amount
	return p

# ---------------------------------------------------------------- maths (pure)

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z).normalized()

## One steering step: turn `v` toward the ballistic line to `offset` by at most `max_deg`, keep the speed. `start` is the
## horizontal direction at launch, the result never leaves it sideways by more than `yaw_deg`.
static func steer(v: Vector3, offset: Vector3, gravity: float, max_deg: float, start: Vector3, yaw_deg: float) -> Vector3:
	var speed := v.length()
	if speed < 0.5 or offset.length_squared() < 0.0001 or max_deg <= 0.0:
		return v
	var time := offset.length() / speed
	var want := (offset + Vector3.UP * (0.5 * gravity * time * time)).normalized()
	var now := v / speed
	var angle := now.angle_to(want)
	if angle > PI - 0.01:
		return v
	var dir := want if angle <= deg_to_rad(max_deg) else now.slerp(want, deg_to_rad(max_deg) / angle).normalized()
	var limit := deg_to_rad(yaw_deg)
	var level := flat(dir)
	if start.length_squared() > 0.5 and level.length_squared() > 0.5:
		var side := start.signed_angle_to(level, Vector3.UP)
		if absf(side) > limit:
			dir = dir.rotated(Vector3.UP, clampf(side, -limit, limit) - side)
	return dir * speed

## Launch direction after the small correction at the contact itself.
static func lead(v: Vector3, offset: Vector3, gravity: float, p: Profile) -> Vector3:
	return steer(v, offset, gravity, p.lead, flat(v), 180.0 if p.lead >= 180.0 else p.yaw)

## Points of the steered flight from `from` until it meets `goal`. Empty = this flight cannot get there.
static func plan(from: Vector3, v: Vector3, goal: Vector3, gravity: float, p: Profile, catch_radius: float, seconds: float, accel: float) -> PackedVector3Array:
	var out := PackedVector3Array([from])
	var at := from
	var start := flat(v)
	var time := 0.0
	while time < seconds:
		time += STEP
		v = steer(v, goal - at, gravity, p.turn * STEP, start, p.yaw)
		v = keep_speed(v, p.min_speed, accel * STEP)
		v.y -= gravity * STEP
		var next := at + v * STEP
		out.append(next)
		if Geometry3D.get_closest_point_to_segment(goal, at, next).distance_to(goal) <= catch_radius:
			out.append(goal)
			return out
		if (goal - next).dot(v) < 0.0:
			break
		at = next
	return PackedVector3Array()

static func keep_speed(v: Vector3, minimum: float, step: float) -> Vector3:
	var speed := v.length()
	return v if speed >= minimum or speed < 0.5 else v / speed * minf(minimum, speed + step)

# ---------------------------------------------------------------- candidates

static func label_of(trap: Node) -> String:
	return str(trap.call("throw_label")) if trap.has_method("throw_label") else "BLAST"

static func point_of(trap: Node3D, from: Vector3) -> Vector3:
	return trap.call("throw_point", from) if trap.has_method("throw_point") else trap.global_position

func _accepts(trap: Node3D, from: Vector3) -> bool:
	if trap.has_method("accepts_throw"):
		return bool(trap.call("accepts_throw", from))
	return trap is ExplosiveBarrel and trap.is_in_group(Launch.PROP_GROUP) \
			and trap.global_position.distance_to(player.global_position) >= _t().magnet_barrel_gap

func _candidates() -> Array:
	var out := get_tree().get_nodes_in_group(GROUP)
	out.append_array(get_tree().get_nodes_in_group(&"explosive"))
	return out

func _sees(a: Vector3, b: Vector3, skip: Array) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a, b, 1)
	var rids: Array[RID] = []
	for n: Node in skip:
		if n is CollisionObject3D:
			rids.append(n.get_rid())
		if not n.is_in_group(Launch.GROUP):
			# A hazard may carry its own trigger, glass or frame bodies.
			for part: CollisionObject3D in n.find_children("*", "CollisionObject3D", true, false):
				rids.append(part.get_rid())
	ray.exclude = rids
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

## A hazard may be built from several bodies. Only the last half metre may touch something else.
func _open(path: PackedVector3Array, skip: Array) -> bool:
	var i := 0
	while i < path.size() - 1:
		var j := mini(i + 5, path.size() - 1)
		var end := path[j]
		if j == path.size() - 1:
			end = end.move_toward(path[i], 0.3)
		if not _sees(path[i], end, skip):
			return false
		i = j
	return true

## Best hazard for a body that leaves with velocity `v`. `aim` / `aim_from` is what the angle is measured against (the launch
## direction for a kick, the crosshair for a sling). `path_end` limits a pull to hazards beside its path.
## Returns {} or {trap, velocity, profile, point}.
func find(n: Node3D, v: Vector3, action: StringName, aim_from: Vector3, aim: Vector3, path_end := Vector3.INF) -> Dictionary:
	var amount := strength()
	if amount <= 0.0 or not is_instance_valid(n) or v.length_squared() < 1.0 or not steers(n):
		return {}
	var rules := CombatRules.current()
	if not rules.strong_magnet and rules.is_strong(n):
		return {}
	var t := _t()
	var p := profile(action, amount, t)
	var from := Launch.point_of(n)
	var eye := _eye()
	var facing := _facing()
	var gravity := Launch.effective_gravity(n, t.ragdoll_gravity)
	var options: Array = []
	for item in _candidates():
		var trap := item as Node3D
		if trap == null or trap == n or not trap.is_inside_tree() or not _accepts(trap, from):
			continue
		var goal := point_of(trap, from)
		var offset := goal - from
		var dist := offset.length()
		if dist > p.reach or dist < 0.3:
			continue
		var extra := float(trap.call("magnet_radius")) * amount if trap.has_method("magnet_radius") else 0.0
		var slack := rad_to_deg(atan2(extra, dist))
		var error := rad_to_deg(flat(aim).angle_to(flat(goal - aim_from))) if action != &"sling" else rad_to_deg(aim.angle_to(goal - aim_from))
		if error > p.cone + slack:
			continue
		# Never across or behind the view.
		if rad_to_deg(facing.angle_to(goal - eye)) > t.magnet_view_deg:
			continue
		if path_end.is_finite():
			var near := Geometry3D.get_closest_point_to_segment(goal, from, path_end)
			if near.distance_to(goal) > t.magnet_pull_radius * amount + extra:
				continue
		options.append([error / maxf(p.cone, 0.01) + 0.4 * dist / p.reach, trap, goal])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in mini(options.size(), 4):
		var trap: Node3D = options[k][1]
		var goal: Vector3 = options[k][2]
		var start := lead(v, goal - from, gravity, p)
		var path := plan(from, start, goal, gravity, p, t.magnet_catch_radius, t.magnet_plan_time, t.magnet_accel)
		if not path.is_empty() and _open(path, [n, trap]):
			return {"trap": trap, "velocity": start, "profile": p, "point": goal}
	return {}

## Characters only. Props keep their own throw.
static func steers(n: Node) -> bool:
	return not n is RigidBody3D and n.get("damageable") is Damageable

func _eye() -> Vector3:
	return player.get("camera_rig").camera.global_position

func _facing() -> Vector3:
	return -player.get("camera_rig").camera.global_basis.z

# ---------------------------------------------------------------- flight

## Call after Launch.launch (a launch ends the previous flight).
func track(n: Node3D, found: Dictionary) -> void:
	if found.is_empty() or not is_instance_valid(n):
		return
	forget(n)
	flights.append({"target": n, "trap": found["trap"], "profile": found["profile"], "start": flat(found["velocity"]), "los": 0.0})

func forget(n: Node) -> void:
	for f in flights.duplicate():
		if not is_instance_valid(f["target"]) or f["target"] == n:
			flights.erase(f)

func is_steering(n: Node) -> bool:
	for f in flights:
		if f["target"] == n:
			return true
	return false

func interrupt() -> void:
	flights.clear()

func _physics_process(dt: float) -> void:
	for f in flights.duplicate():
		if not _advance(f, dt):
			flights.erase(f)

func _advance(f: Dictionary, dt: float) -> bool:
	var n: Variant = f["target"]
	var trap: Variant = f["trap"]
	if not is_instance_valid(n) or not is_instance_valid(trap) or not n.is_inside_tree() or not trap.is_inside_tree():
		return false
	if not Launch.is_launched(n) or not Lash.live_target(n) or (n.has_method("is_suspended") and n.call("is_suspended")):
		return false
	var at := Launch.point_of(n)
	if not _accepts(trap, at):
		return false
	var goal := point_of(trap, at)
	var offset := goal - at
	var v := Launch.body_velocity(n)
	if offset.length() < 0.35 or v.length() < 1.5 or offset.dot(v) <= 0.0:
		return false
	f["los"] -= dt
	if f["los"] <= 0.0:
		f["los"] = _t().magnet_los_interval
		if not _sees(at, goal.move_toward(at, minf(0.3, offset.length() * 0.5)), [n, trap]):
			return false
	var clock: Variant = n.get("local_time")
	var own: float = dt * (clock.scale if clock is LocalTime else 1.0)
	var p: Profile = f["profile"]
	var gravity := Launch.effective_gravity(n, _t().ragdoll_gravity)
	var next := keep_speed(steer(v, offset, gravity, p.turn * own, f["start"], p.yaw), p.min_speed, _t().magnet_accel * own)
	Launch.add_velocity(n, next - v)
	return true
