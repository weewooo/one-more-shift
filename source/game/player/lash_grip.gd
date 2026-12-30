class_name LashGrip
extends RefCounted
## One body held on the hook (key kept down). It floats in front of the aim at the distance where it was caught and is steered
## freely: a damped spring on its mean velocity, with a limit for force and speed. It never sets a position, except to put a
## body back that a wall has already passed. Whatever it meets is hurt by speed, again and again.
## Works on the body's own clock (LocalTime): a hit stop really stops it. Numbers: CombatTuning group Hold.
## Network: the side that holds steers, the host alone hurts (see `carried`).

const SHIELD_LAYER := 4                    ## enemy bullets end on what hangs in front of the player
const REACH := 0.75                        ## m around the chest in which other bodies are met
const SKIN := 0.45                         ## m the chest stays away from a surface
const TICK := 1.0 / 120.0
const LIMBS := 1.3                         ## m from the chest to the farthest hand, head or foot
const BUMP := 4.0                          ## m/s that only something solid takes from him within one tick

signal slammed(speed: float, at: Vector3, normal: Vector3)
signal struck(victim: Node3D, speed: float)

var n: Node3D
var player: CharacterBody3D
var camera: Camera3D
var t: CombatTuning
var spring := Vector4.ZERO                 ## stiffness rad/s, damping ratio, most m/s2, most m/s
var reach := 5.0                           ## m from the eye right now
var want := 5.0                            ## m the player asked for
var longest := 35.0
var age := 0.0
var limit := INF                           ## s until he tears himself free
var blocked := 0.0                         ## s without a clear line from the eye
var speed := 0.0
var pull := Vector3.ZERO                   ## m/s2 the rope has to give, for hand, camera and sound
var latched := false                       ## option "toggle": the key is up, he stays
var hurts := true                          ## false on the PC of the guest: he sees and hears the blow, the host counts it
var _goal := Vector3.INF
var _last := Vector3.INF
var _driven := Vector3.INF                 ## velocity he was given in the last tick
var _met := {}                             ## instance id -> age from which it can be hurt again
var _slam_at := -1.0
var _astray := 0.0
var _detour := Vector3.INF                 ## where he goes first when something stands between him and the player
static var _query: PhysicsShapeQueryParameters3D

# ---------------------------------------------------------------- what can be held, and how

## Characters and loose things. Parts of a machine (doors, levers) keep the plain pull that tears or trips them.
static func holds(node: Node) -> bool:
	if node is LashableProp:
		return not (node as LashableProp).freeze and not node is CabinetDoor and not node is HazardTrigger
	return HazardMagnet.steers(node)

static func feel_of(node: Node, tune: CombatTuning) -> Vector4:
	if node is RigidBody3D:
		return tune.grip_light.lerp(tune.grip_drum, clampf(((node as RigidBody3D).mass - 3.0) / 25.0, 0.0, 1.0))
	if node is Rifleman and (node as Rifleman).config.heavyweight:
		return tune.grip_heavy
	return tune.grip_guard if node is Rifleman and (node as Rifleman).config.shield else tune.grip_man

## Seconds until he frees himself. Every further grip on the same man is shorter, so he cannot be kept off the floor for good.
static func seconds_for(node: Node, tune: CombatTuning) -> float:
	if node is RigidBody3D:
		return tune.grip_prop_time
	var share := 1.0
	if node is Rifleman:
		var cfg := (node as Rifleman).config
		share = tune.grip_share_heavy if cfg.heavyweight else (tune.grip_share_guard if cfg.shield else 1.0)
	return CombatRules.current().sling_hold_time * share * pow(tune.grip_tired, _grips(node, tune))

static func _grips(node: Node, tune: CombatTuning) -> int:
	var seen: Array = node.get_meta(&"grips", [0, 0])
	return int(seen[0]) if (Engine.get_physics_frames() - int(seen[1])) * TICK < tune.grip_rest else 0

static func start(node: Node3D, by: CharacterBody3D, cam: Camera3D, tune: CombatTuning, distance: float, farthest: float) -> LashGrip:
	var g := LashGrip.new()
	g.n = node
	g.player = by
	g.camera = cam
	g.t = tune
	g.spring = feel_of(node, tune)
	g.longest = farthest
	g.want = clampf(distance, tune.grip_near, farthest)
	g.reach = clampf(cam.global_position.distance_to(Launch.point_of(node)), tune.grip_near, farthest)
	g.limit = seconds_for(node, tune)
	node.set_meta(&"grips", [_grips(node, tune) + 1, Engine.get_physics_frames()])
	g._shield(true)
	return g

func finish() -> void:
	if not is_instance_valid(n):
		return
	n.set_meta(&"grips", [int((n.get_meta(&"grips", [1, 0]) as Array)[0]), Engine.get_physics_frames()])
	_shield(false)

func _shield(on: bool) -> void:
	if n is Rifleman:
		for pb: PhysicalBone3D in (n as Rifleman).physical.bones:
			pb.collision_layer = (pb.collision_layer | SHIELD_LAYER) if on else (pb.collision_layer & ~SHIELD_LAYER)

func alive() -> bool:
	var health: Variant = n.get("damageable")
	return health is Damageable and (health as Damageable).alive

## 0 = calm, 1 = he is about to be free. The dead never get free.
func strain() -> float:
	return clampf(1.0 - (limit - age) / t.grip_warn, 0.0, 1.0) if alive() or n is RigidBody3D else 0.0

func spent() -> bool:
	return age >= limit and (alive() or n is RigidBody3D)

## The body is still something that can hang here.
func fit() -> bool:
	if not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree() or not Launch.is_launched(n):
		return false
	if n is LashableProp:
		return not (n as LashableProp).broken and n.is_in_group(Launch.PROP_GROUP)
	return not (n is Rifleman and ((n as Rifleman).physical.is_pinned() or (n as Rifleman).mode == Rifleman.Mode.GONE))

## Guest: the host has given this body to somebody else, it goes its own way there.
func lost() -> bool:
	return _astray > 0.7

func nearer(metres: float) -> void:
	want = clampf(want - metres, t.grip_near, longest)

func rebase(shift: Vector3) -> void:
	_goal -= shift
	_last -= shift

# ---------------------------------------------------------------- steering

## New velocity of a body that is `offset` away from its goal. Pure. Force and speed are limited, so nothing winds up. Farther than
## `soft` m from the goal the force may be `most` instead of how.z: he is torn back under the crosshair, then settles gently.
static func follow(v: Vector3, offset: Vector3, lead: Vector3, how: Vector4, dt: float, soft := INF, most := 0.0) -> Vector3:
	most = maxf(most, how.z)
	var push := offset * how.x * how.x - (v - lead) * 2.0 * how.y * how.x
	var next := v + push.limit_length(most if offset.length() > soft else how.z) * dt
	# He brakes in time: never faster toward the goal than the force can stop.
	var far := offset.length()
	if far > 0.01:
		var way := offset / far
		var over := (next - lead).dot(way) - sqrt(2.0 * how.z * (minf(far, soft) + 0.08) + 2.0 * most * maxf(0.0, far - soft))
		if over > 0.0:
			next -= way * minf(over, most * 1.5 * dt)
	return next.limit_length(how.w)

## Degrees between the crosshair and him.
func off_aim() -> float:
	return rad_to_deg((-camera.global_basis.z).angle_to(Launch.point_of(n) - camera.global_position))

## Point under the crosshair at rope length. In front of a wall it lies on the wall. Who comes in fast is steered into the
## wall and hits it, who is slow stops in front of it.
func goal(hits := true) -> Vector3:
	var eye := camera.global_position
	var fwd := -camera.global_basis.z
	var hit := _ray(eye, eye + fwd * (reach + SKIN))
	if hit.is_empty():
		return eye + fwd * reach
	var there: float = eye.distance_to(hit["position"])
	if hit["collider"] is Node and (hit["collider"] as Node).is_in_group(&"hazard"):
		return eye + fwd * minf(reach, there + 0.8)        # right into the trap, not in front of it
	var rest := maxf(there - SKIN / maxf(0.35, absf(fwd.dot(hit["normal"]))), minf(t.grip_near * 0.6, there * 0.5))
	var to := eye + fwd * minf(there, reach) - Launch.point_of(n)
	if hits and speed > t.slam_speed and to.length() > 0.8 and age - _slam_at > 0.25:
		return eye + fwd * minf(reach, there + 2.0)
	return eye + fwd * minf(rest, reach)

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	if n is CollisionObject3D:
		q.exclude = [(n as CollisionObject3D).get_rid()]
	return camera.get_world_3d().direct_space_state.intersect_ray(q)

static func clock(node: Node) -> float:
	var lt: Variant = node.get("local_time")
	return (lt as LocalTime).scale if lt is LocalTime else 1.0

func step(dt: float) -> void:
	age += dt
	var own := dt * clock(n)
	reach = move_toward(reach, want, t.grip_reel * dt)
	var at := _inside(Launch.point_of(n))
	var to := _detour if _detour.is_finite() else goal()
	var lead := (to - _goal) / dt if _goal.is_finite() else Vector3.ZERO
	_goal = to
	# A fast turn must not leave him behind: the farther he is from the crosshair, the harder the rope tears.
	var soft := maxf(0.6, reach * tan(deg_to_rad(t.grip_loose)))
	var late := smoothstep(t.grip_loose, t.grip_leash, off_aim())
	var how := spring
	how.w = lerpf(spring.w, clampf(reach * t.grip_catch, 45.0, 90.0) * sqrt(spring.z / t.grip_man.z), late) if late > 0.0 else spring.w
	lead = lead.limit_length(how.w) * t.grip_lead
	var v := Launch.body_velocity(n)
	speed = v.length()
	hurts = _host()
	_bump(at, v)
	var next := follow(v, to - at, lead, how, own, soft, how.w * 14.0 if late > 0.0 else spring.z)
	pull = (next - v) / maxf(own, 0.0001) + Vector3.UP * 9.8
	next = _meet(at, next, own)
	_driven = next
	Launch.add_velocity(n, next - v + Vector3.UP * Launch.effective_gravity(n, t.ragdoll_gravity) * own)
	_pose(own)
	stay_up(n)
	_last = at
	var wall := _ray(camera.global_position, at)
	if wall.is_empty() or wall["collider"] is RigidBody3D:
		blocked = maxf(0.0, blocked - dt * 3.0)
		if _detour.is_finite():
			_detour = Vector3.INF if _past(at) else at + at.direction_to(camera.global_position) * 1.2
	else:
		blocked += dt
		_detour = _way_round(at, wall)
	var copy := Launch._copy(n)
	if copy != null:
		_astray = _astray + dt if copy.gap() > 2.5 + speed * 0.2 else maxf(0.0, _astray - dt)

## The eye sees his chest again, but his legs may still hang over the edge he came round. Along the rope the way is free, so he
## goes on there until nothing of him is behind it any more.
func _past(at: Vector3) -> bool:
	if at.distance_to(camera.global_position) < t.grip_near:
		return true
	var place := goal(false)
	return _parts(n).all(func(part: Node3D) -> bool: return _ray(part.global_position, place).is_empty())

## Beside or above what stands between the eye and him: the nearest point that both can see. He slides round it instead of falling off.
func _way_round(at: Vector3, wall: Dictionary) -> Vector3:
	var eye := camera.global_position
	var line := eye.direction_to(at)
	var side := line.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.5:
		return Vector3.INF
	if side.dot(goal() - at) < 0.0:
		side = -side                            # first the side to which the player is turning
	var middle := (wall["position"] as Vector3) + line * 0.3
	for far: float in [0.9, 1.7, 2.8]:
		for way: Vector3 in [side, Vector3.UP, -side]:
			var p := middle + way * far
			if _ray(eye, p).is_empty() and _ray(p, at).is_empty():
				return p
	return Vector3.INF

func _host() -> bool:
	return Launch._copy(n) == null and not (n is LashableProp and NetShare.guest() and n.has_meta(&"net_hash"))

## The chest passed through something solid between two ticks: back to this side, without the speed that brought it there.
func _inside(at: Vector3) -> Vector3:
	if not _last.is_finite() or _last.distance_squared_to(at) < 0.0001:
		return at
	var hit := _ray(_last, at)
	if hit.is_empty() or not hit["collider"] is StaticBody3D:
		return at
	var normal: Vector3 = hit["normal"]
	var back: Vector3 = hit["position"] + normal * 0.25 - at
	for part: Node3D in _parts(n):
		part.global_position += back
	var v := Launch.body_velocity(n)
	Launch.add_velocity(n, -normal * minf(0.0, v.dot(normal)))
	return at + back

static func _parts(node: Node) -> Array:
	var root := Launch._lash_body(node)
	return Launch._bodies(node, root) if root != null else []

## Held bodies never count as lying on the floor, otherwise they would get up in the air.
static func stay_up(node: Node) -> void:
	if node is Rifleman:
		(node as Rifleman).physical.grounded = 0.0
		(node as Rifleman).physical.age = minf((node as Rifleman).physical.age, 1.0)
		if (node as Rifleman).physical.corpse != null:
			(node as Rifleman).physical.corpse.wake()
	elif node is TargetDummy:
		(node as TargetDummy)._grounded = 0.0
		(node as TargetDummy)._age = minf((node as TargetDummy)._age, 1.0)
	elif node is LashableProp:
		(node as LashableProp).keep_flying()

## The rope sits on the chest: the trunk comes upright, leans into the way it is pulled, arms and legs trail behind.
func _pose(own: float) -> void:
	if not n is Rifleman or own <= 0.0:
		return
	var body := (n as Rifleman).physical
	if not body.simulating or body.bones.is_empty():
		return
	var living := alive()
	var up := body.torso_basis().y
	var level := (pull - Vector3.UP * 9.8).limit_length(200.0)
	var v := Launch.body_velocity(n).limit_length(30.0)
	# The rope sits on the chest and goes first, hips and legs hang behind it.
	var lean := (Vector3.UP + v * t.grip_lean + level * 0.002).normalized()
	var axis := up.cross(lean)
	var turn := axis.normalized() * up.angle_to(lean) * (t.grip_upright if living else t.grip_upright * 0.45) if axis.length_squared() > 0.0001 else Vector3.ZERO
	turn += Vector3.UP * (sin(age * 0.8 + float(n.get_instance_id() % 7)) * 1.5)      # turns slowly on the rope
	var fear := strain()
	if living:
		# Every now and then he throws himself about, near the end without a pause.
		var fit_ := maxf(fear, smoothstep(0.55, 0.95, sin(age * 3.1)) * 0.45)
		turn += Vector3(sin(age * 17.0), sin(age * 13.0 + 1.0) * 0.6, sin(age * 19.0 + 2.0)) * 9.0 * fit_
	var s := Launch._body_scale(n, n)
	var k := 1.0 - exp(-(10.0 if living else 4.0) * own)
	for nm: String in ["Hips", "Spine", "Spine1", "Spine2"]:
		var pb := body.by_name.get(nm) as PhysicalBone3D
		if pb != null:
			pb.angular_velocity = pb.angular_velocity.lerp(turn * s, k)
	var drag := v + level * 0.02
	if drag.length() > 1.5:
		Launch.fold(n, drag, drag.length() * own * t.grip_trail)

# ---------------------------------------------------------------- what he meets

func _tags(more: Array) -> Array:
	var own: Variant = n.get("launch_tags") if not n is LashableProp else n.get("tags")
	return Launch.merge_tags(own if own is Array else [], more)

func _meet(at: Vector3, v: Vector3, own: float) -> Vector3:
	var fast := v.length()
	if fast < 1.0:
		return v
	if fast >= t.strike_speed:
		v = _strike(at + v * own, v)
	var dir := v.normalized()
	var hit := _ray(at, at + dir * (SKIN + v.length() * own * 2.0))
	if hit.is_empty():
		return v
	var normal: Vector3 = hit["normal"]
	var into := -v.dot(normal)
	if into <= 0.0:
		return v
	var thing: Object = hit["collider"]
	if thing is Node and (thing as Node).is_in_group(&"hazard"):
		return v                                # the trap itself decides, see EnemyPhysical._check_impacts and the kill zones
	if thing is LashableProp and not (thing as LashableProp).freeze:
		return _shove(thing as LashableProp, v, into, hit["position"])
	if into >= t.slam_speed and age - _slam_at > t.slam_gap:
		_slam(into, hit, dir)
	return v + normal * into * (1.0 + t.slam_bounce)

## Head, arms or feet often arrive before the chest and take the speed away. What he had until then counts, not the rest of it.
func _bump(at: Vector3, v: Vector3) -> void:
	if n is RigidBody3D or not _driven.is_finite() or age - _slam_at <= t.slam_gap:
		return                                   # loose things notice their contacts themselves
	var lost := _driven - v
	if lost.length() < BUMP:
		return
	var hit := _ray(at, at + lost.normalized() * LIMBS)
	if hit.is_empty() or (hit["collider"] is Node and (hit["collider"] as Node).is_in_group(&"hazard")) or hit["collider"] is LashableProp:
		return
	var into := -_driven.dot(hit["normal"])
	if into >= t.slam_speed:
		_slam(into, hit, _driven.normalized())

## Against wall, floor, ceiling or a machine.
func _slam(into: float, hit: Dictionary, dir: Vector3) -> void:
	_slam_at = age
	into = minf(into, t.grip_hurt_most)
	var at: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var place := "floor" if normal.y > 0.65 else "wall"
	var tags := _tags(["swing", "environment:" + place])
	if not hurts:
		slammed.emit(into, at, normal)
		return
	var thing := hit["collider"] as Node
	if thing != null and thing.has_method("on_impact"):
		thing.call("on_impact", into, {"tags": tags, "dir": dir, "point": at})
	if n is Rifleman:
		(n as Rifleman).physical._last_impact = Engine.get_physics_frames()      # this hit is counted here
	if n is LashableProp:
		(n as LashableProp).slam(into, dir)
	else:
		(n.get("damageable") as Damageable).take_damage((into - t.slam_speed) * t.slam_damage + 4.0, {"source": "impact", "environment": place,
				"point": at, "dir": dir, "impulse": 0.0, "tags": tags})
	if is_instance_valid(n):
		Launch.hit_stop(n, t.slam_stop * clampf(into / 20.0, 0.4, 1.3), t.hit_stop_scale)
	slammed.emit(into, at, normal)

## A loose thing in the way flies on with part of his speed and hurts whatever it meets itself.
func _shove(thing: LashableProp, v: Vector3, into: float, at: Vector3) -> Vector3:
	var id := thing.get_instance_id()
	if into < t.strike_speed or age < float(_met.get(id, -1.0)):
		return v
	_met[id] = age + t.strike_gap
	var share := clampf(_mass() / (_mass() + thing.mass), 0.2, 0.9)
	if not hurts:
		struck.emit(thing, into)
		return v
	Launch.launch(thing, v * share * 1.2 + Vector3.UP * 1.5, {"tags": _tags(["swing"]), "source": "swing"})
	thing.on_impact(into, {"tags": _tags(["swing"]), "dir": v.normalized(), "point": at})
	struck.emit(thing, into)
	return v * (1.0 - 0.45 * (1.0 - share))

func _mass() -> float:
	return (n as RigidBody3D).mass if n is RigidBody3D else (130.0 if n is Rifleman and (n as Rifleman).config.heavyweight else 80.0)

## Everybody who stands in the way.
func _strike(at: Vector3, v: Vector3) -> Vector3:
	if _query == null:
		_query = PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = REACH
		_query.shape = ball
		_query.collision_mask = 8
	_query.transform = Transform3D(Basis.IDENTITY, at)
	for found in camera.get_world_3d().direct_space_state.intersect_shape(_query, 6):
		var other := LashableProp.victim_of(found["collider"]) as Node3D
		if other == null or other == n or age < float(_met.get(other.get_instance_id(), -1.0)) or not Lash.live_target(other):
			continue
		var way := v.normalized()
		var side := Launch.point_of(other) - at
		if side.length() > 0.2 and side.normalized().dot(way) < -0.3:
			continue                             # already behind him
		_met[other.get_instance_id()] = age + t.strike_gap
		_knock(other, v)
		v *= t.strike_keep
	return v

func _knock(other: Node3D, v: Vector3) -> void:
	v = v.limit_length(t.grip_hurt_most)
	var fast := v.length()
	if not hurts:
		struck.emit(other, fast)
		return
	var weight := clampf(_mass() / 80.0, 0.15, 1.6)
	var hurt := ((fast - t.strike_speed) * t.strike_damage + 8.0) * weight
	if n is LashableProp:
		(n as LashableProp).hit_again(other)
		(n as LashableProp).hit_victim(other, fast, v)
		if not is_instance_valid(n):
			return
	else:
		var tags := _tags(["swing", "dummy_collision"])
		var info := {"source": "impact", "point": Launch.point_of(other), "dir": v.normalized(), "impulse": 0.0, "tags": tags}
		if other is Rifleman and (other as Rifleman).config.heavyweight:
			(other as Rifleman)._apply_stagger((other as Rifleman).react.on_hit(other.config.stagger_threshold, false, false), v.normalized())
		else:
			Launch.launch(other, v * t.strike_throw * minf(weight, 1.1) + Vector3.UP * t.strike_lift, info)
		(other.get("damageable") as Damageable).take_damage(hurt, info)
		if alive():
			(n.get("damageable") as Damageable).take_damage(hurt * t.strike_share, {"source": "impact", "point": Launch.point_of(n), "dir": -v.normalized(),
					"impulse": 0.0, "tags": _tags(["swing"])})
		Launch.hit_stop(n, t.strike_stop, t.hit_stop_scale)
	struck.emit(other, fast)

# ---------------------------------------------------------------- two players

static var _guests := {}                   ## body id -> [grip, tick of the last word from the guest]

## Host: the guest holds this body and has just moved it here. He steers, the host decides what it hits.
static func carried(node: Node3D, at: Vector3, velocity: Vector3, who: Node, dt: float) -> void:
	var id := node.get_instance_id()
	var tick := Engine.get_physics_frames()
	var row: Array = _guests.get(id, [])
	if row.is_empty() or tick - int(row[1]) > 60 or row[0].player != who:
		var g := LashGrip.new()
		g.n = node
		g.player = who as CharacterBody3D
		g.camera = who.get("camera_rig").camera
		g.t = load("res://game/data/default_combat.tres")
		row = [g, tick]
	row[1] = tick
	_guests[id] = row
	var grip: LashGrip = row[0]
	grip.age += dt
	stay_up(node)
	var gap := at - Launch.point_of(node)
	var v := velocity.limit_length(40.0) + (gap * 12.0).limit_length(30.0)      # between two words of the guest (50 ms) more than half of the gap closes
	Launch.add_velocity(node, v - Launch.body_velocity(node))
	Launch.add_velocity(node, grip._meet(Launch.point_of(node), v, dt) - v)
	for old: int in _guests.keys():
		if tick - int(_guests[old][1]) > 60:
			_guests.erase(old)

## Somebody else has this body on his hook. The first one keeps it.
static func taken(node: Node, by: Node) -> bool:
	var row: Array = _guests.get(node.get_instance_id(), [])
	if not row.is_empty() and row[0].player != by and Engine.get_physics_frames() - int(row[1]) < 24:
		return true
	if not node.is_inside_tree():
		return false
	for p in Launch.players(node.get_tree()):
		if p != by and p.get("lash") is Lash and (p.get("lash") as Lash).hanging() == node:
			return true
	return false
