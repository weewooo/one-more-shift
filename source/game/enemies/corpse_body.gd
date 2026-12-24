extends RefCounted
## A dead body: it takes over the pose and the speed of the living one in the same tick, gets the push of the bullet at the struck bone and
## from then on is weight, joints and friction, no animation. Bullets into the body go on pushing it.
## For half a second the last strength fades: a friction in the joints that goes out of one leg first, then the other, then the trunk, and
## arms that reach for the wound, for balance and for the floor (last_strength.gd). After that nothing drives the body ever again.
## One object per life, made by EnemyPhysical.die() and dropped by EnemyPhysical.stop(), which is the only reset a pooled body needs.

const Joints := preload("res://game/enemies/rag_joints.gd")
const Push := preload("res://game/data/enemies/bullet_push.gd")
const Struggle := preload("res://game/enemies/struggle.gd")
const Strength := preload("res://game/enemies/last_strength.gd")
const REST := 1 << 6            ## layer of the trunk of a body that has come to rest: the next one falls over it
const REST_ON := ["Hips", "Spine", "Spine2", "LeftUpLeg", "RightUpLeg"]
const MOST := 8                 ## awake at once, the oldest ones that lie on something go to sleep first
const ARMS := 3.0               ## little, they are moved by last_strength.gd
const TRUNK := 22.0             ## Nm, friction while the body still has some tension
const LEGS := 105.0
const LIMP := 2.0
const TRUNK_TIME := 0.55        ## s until the tension is gone
const FIRST_LEG := 0.06         ## s, the legs never let go together
## How long he still stands and fights after the deadly hit, s from to:
## usually 1.5 to 3 s with steps in all directions. One in eight goes down at once, one in five staggers on for over 3 s. It is
## time in which his legs still work, not slow motion and not less weight.
const STANDS := {&"light": Vector2(0.9, 2.1), &"zombie": Vector2(0.8, 1.8), &"head": Vector2(0.08, 0.25), &"runner": Vector2(0.04, 0.14),
	&"heavy": Vector2(0.0, 0.05), &"blast": Vector2(0.0, 0.0)}
const REACH := 0.75             ## s the arms still answer
const OTHER_LEG := 0.34
const GIVE_WAY: Array[float] = [0.0, 0.24, 0.40, 0.55, 0.70, 0.90]      ## s, one knee after the other, then the trunk if it still stands
const BONE_SPEED := 8.0         ## m/s one hit may add to the struck bone, the rest of the push goes into the whole body
const LYING := 1.25             ## friction and weight eat most of a push on the floor
const JUMP := 2.2
const GUIDE := 45.0             ## 1/s2, and at most m/s2
const GUIDE_MOST := 16.0
const CALM := 0.3               ## m/s, slower than this on the floor for CALM_TIME = asleep
const CALM_TIME := 0.35

static var _awake: Array = []

var body: EnemyPhysical
var age := 0.0
var asleep := false
var lying := 0.0                ## s with support under the hips
var _calm := 0.0
var _tension := 1.0
var _first := "Left"            ## side whose leg gives way first
var _blank := 0.0               ## s he still stands before anything gives
var _stiff := 1.0               ## how long the other leg holds, 0 = both go at once
var _luck := RandomNumberGenerator.new()
var _last := 1.0
var _tick := 0
var _folds := 0
var _hit_at := -1.0
var _goal := Vector3.ZERO       ## see guide()
var _guided := 0.0
var balance: Struggle           ## while he still stumbles on
var _owed := Vector3.ZERO       ## turn that waits until the legs give way
var strength := Strength.new()
var _on_feet := false           ## he died while he was already struggling
var _bow := true                ## may still be in need of _tip_over()
var _landed := false            ## has come down once, from here on shots find a lying body
var _way := Vector3.ZERO        ## he goes over this way when nothing else decides

func begin(owner_body: EnemyPhysical, info: Dictionary, standing: Struggle = null) -> void:
	body = owner_body
	_last = body.lt.scale
	for pb in body.bones:
		pb.collision_layer = EnemyPhysical.CORPSE_LAYER
		pb.collision_mask |= REST
	_awake.append(self)
	if _awake.size() > MOST - 2:      # too many: the oldest one that still stumbles gives up
		for other in _awake:
			if other != self and other.balance != null:
				other.balance.finish(false, "crowd")
				break
	var actor := body.get_parent() as Rifleman
	_luck.seed = hash(actor.equipment_seed if actor != null and actor.equipment_seed >= 0 else body.get_instance_id())      # both players see the same fall
	var bone := String(info.get("hit_bone", "")).trim_prefix(EnemyRig.P)
	var shot := info.get("weapon") is WeaponDef
	if int(info.get("zone", WeaponDef.Zone.BODY)) == WeaponDef.Zone.HEAD and info.has("zone"):
		_tension = 0.6
	_first = _weak_side(bone)
	if info.get("source") == "hazard":
		_tension = 0.0
		_stiff = 0.0
	if int(info.get("pellet_hits", 1)) > 3:
		_tension *= 0.4          # nobody keeps his running pose through a shotgun blast
		_stiff *= 0.4
	_on_feet = standing != null
	_blank = _stands(info)
	_hold()
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	_reach_out(info, bone, dir)
	if shot:
		if not body.by_name.has(bone):
			bone = "Spine2"
		var push := Push.dead(info["weapon"]) * maxi(1, int(info.get("pellet_hits", 1)))
		var at: Vector3 = info.get("point", (body.by_name[bone] as PhysicalBone3D).global_position)
		if _blank > 0.05 and push < 150.0:
			balance = standing
			if balance == null:
				balance = Struggle.new()
				if not balance.begin(body, actor.hit_react, body.gait_pose, (body.by_name["Hips"] as PhysicalBone3D).linear_velocity / maxf(body.lt.scale, 0.02), false, _luck.randi()):
					balance = null
			if balance != null:
				balance.dying(_blank)
				balance.hit(bone, at, dir, Push.of_hit(info))
				_jerk(bone, dir, push)
				return
		strike(bone, at, dir, push)
		_tip(dir, push, bone, info.get("point", Vector3.INF))
	elif float(info.get("impulse", 0.0)) > 0.0 and info.has("point"):
		strike(_nearest(info["point"]), info["point"], dir, 14.0 * float(info["impulse"]))

## The struck part of a body that still stands gives, the rest is a matter of his strength.
func _jerk(bone: String, dir: Vector3, push: float) -> void:
	var struck := body.by_name[bone] as PhysicalBone3D
	struck.linear_velocity += dir.normalized() * minf(push * 0.3 / struck.mass, 3.0) * body.lt.scale

func _stands(info: Dictionary) -> float:
	if body.age > 0.05 and not _on_feet or info.get("source") in ["hazard", "impact", "explosion", "kick", "slide_kick", "lash"]:
		return 0.0
	var actor := body.get_parent() as Rifleman
	if actor == null or actor.injury.legs_lost() > 0:
		return 0.0
	var speed := (body.by_name["Hips"] as PhysicalBone3D).linear_velocity.slide(Vector3.UP).length() / maxf(body.lt.scale, 0.02)
	var kind := &"zombie" if actor.hunt != null else &"light"
	if int(info.get("pellet_hits", 1)) > 3:
		kind = &"blast"
	elif info.get("weapon") is WeaponDef and Push.dead(info["weapon"]) > 80.0:
		kind = &"heavy"
	elif speed > 2.6:
		kind = &"runner"
	elif int(info.get("zone", WeaponDef.Zone.BODY)) == WeaponDef.Zone.HEAD and info.has("zone"):
		kind = &"head"
	var span: Vector2 = STANDS[kind]
	var seconds := _luck.randf_range(span.x, span.y)
	if kind in [&"light", &"zombie"]:
		var draw := _luck.randf()
		if draw < 0.12 and not _on_feet:
			seconds = _luck.randf_range(0.1, 0.35)
		elif draw > 0.8 and kind == &"light":
			seconds = _luck.randf_range(2.1, 2.7)
	return seconds

## What the arms do depends on where he was hit. Zombies do not care for a wound.
func _reach_out(info: Dictionary, bone: String, dir: Vector3) -> void:
	if info.get("source") in ["hazard", "bleed", "impact"] or body.age > 0.05 and not _on_feet:
		return                   # already in the air or in a trap
	var speed := (body.by_name["Hips"] as PhysicalBone3D).linear_velocity / maxf(body.lt.scale, 0.02)
	strength.start(REACH + _blank, speed if speed.length() > 0.8 else dir)
	var near := "Left" if _luck.randf() < 0.5 else "Right"
	if bone.begins_with("Left") or bone.begins_with("Right"):
		near = "Left" if bone.begins_with("Left") else "Right"
	var far := "Right" if near == "Left" else "Left"
	strength.lower = near
	var region := EnemyLook.region_of(bone)
	var actor := body.get_parent() as Rifleman
	var feels := actor != null and actor.hunt == null and info.has("point")
	var flat := dir.slide(Vector3.UP).normalized()
	var behind := flat.dot(body.torso_basis().z) < -0.4
	strength.trunk_for = _blank + 0.35
	if speed.length() > 2.6:
		strength.trunk = (speed.normalized() + Vector3.UP * 0.12).normalized()
	elif behind:
		strength.trunk = (Vector3.UP - flat * 0.35).normalized()
	elif region in [&"torso", &"hips", &"legs"]:
		strength.trunk = (Vector3.UP * 0.75 - flat * (0.75 if region != &"torso" or bone == "Spine" else 0.5)).normalized()
	if int(info.get("pellet_hits", 1)) > 3 or info.get("source") == "explosion":
		strength.trunk = Vector3.ZERO
		strength.plan = {near: Strength.Do.THROWN, far: Strength.Do.THROWN}
	elif region == &"head":
		strength.delay = _blank * 0.6
		strength.trunk = Vector3.ZERO
		strength.plan = {near: Strength.Do.THROWN, far: Strength.Do.LIMP}
	elif behind:
		strength.plan = {near: Strength.Do.THROWN, far: Strength.Do.WIDE}      # in the back: arches, arms fly out
	elif region in [&"l_arm", &"r_arm"]:
		strength.plan[near] = Strength.Do.LIMP
		if feels:
			strength.hold_wound(far, body, bone, info["point"])
	elif feels:
		strength.hold_wound(near, body, bone, info["point"])

## The struck leg, else the leading one while he walks, else the side the bullet came in on or plain chance.
func _weak_side(bone: String) -> String:
	if bone.contains("Leg") or bone.contains("Foot"):
		return "Left" if bone.begins_with("Left") else "Right"
	var speed := (body.by_name["Hips"] as PhysicalBone3D).linear_velocity.slide(Vector3.UP)
	if speed.length() > 0.7 * body.lt.scale:
		var ahead := (body.by_name["LeftFoot"] as PhysicalBone3D).global_position - (body.by_name["RightFoot"] as PhysicalBone3D).global_position
		return "Left" if ahead.dot(speed) > 0.0 else "Right"
	if bone.begins_with("Left") or bone.begins_with("Right"):
		return "Left" if bone.begins_with("Left") else "Right"
	return "Left" if _luck.randf() < 0.5 else "Right"

## He goes over in the direction of the shot, hit low he goes over it. A push through the middle alone would only shift him.
func _tip(dir: Vector3, push: float, bone: String, point: Vector3) -> void:
	var flat := dir.slide(Vector3.UP)
	if flat.length() < 0.1:
		return
	var region := EnemyLook.region_of(bone)
	flat = flat.normalized()
	_way = flat
	var hips := body.by_name["Hips"] as PhysicalBone3D
	var speed := hips.linear_velocity.slide(Vector3.UP) / maxf(body.lt.scale, 0.02)
	var amount := clampf(push / 62.0 * 1.6, 0.6, 3.2) if push < 200.0 else 4.6      # only a full shotgun blast throws him over
	if region == &"head":
		amount = maxf(amount, 1.2)
	elif region in [&"legs", &"hips"] or bone == "Spine":
		amount *= -0.8
	# While he still stands the push only bends him, what brings him down comes when the legs give.
	var later := _blank > 0.15
	_owed = Vector3.UP.cross(flat) * amount * (0.65 if later else 0.0)
	var turn := Vector3.UP.cross(flat) * amount * (0.35 if later else 1.0) * maxf(0.0, 1.0 - speed.length() / 1.6)
	# A runner goes down over his own speed.
	turn += Vector3.UP.cross(speed) * 0.45
	# Hit beside the middle he turns around that shoulder. Nobody is hit exactly in the middle.
	var off := (point - (body.by_name["Spine2"] as PhysicalBone3D).global_position).slide(Vector3.UP) if point.is_finite() else Vector3.ZERO
	turn += Vector3.UP * clampf(off.cross(flat).y * push * 0.6 + _luck.randf_range(-1.6, 1.6), -5.0, 5.0)
	# and over the leg that gives way.
	var weak := (body.by_name[_first + "UpLeg"] as PhysicalBone3D).global_position - hips.global_position
	turn += Vector3.UP.cross(weak.slide(Vector3.UP).normalized()) * _luck.randf_range(0.7, 1.5)
	_turn_trunk(turn)

func _turn_trunk(turn: Vector3) -> void:
	var base := (body.by_name["Hips"] as PhysicalBone3D).global_position.y
	for nm: String in ["Hips", "Spine", "Spine2", "Neck", "Head"]:
		var pb := body.by_name[nm] as PhysicalBone3D
		pb.angular_velocity += turn * body.lt.scale
		pb.linear_velocity += turn.cross(Vector3.UP * (pb.global_position.y - base)) * body.lt.scale

## A knee that is almost straight can carry a body for seconds. This one folds: a single nudge, no muscle.
func _fold(side: String) -> void:
	if not body.by_name.has(side + "Leg") or body.gone.has(side + "Leg"):
		return
	var thigh := body.by_name[side + "UpLeg"] as PhysicalBone3D
	var shin := body.by_name[side + "Leg"] as PhysicalBone3D
	if (thigh.global_basis.y.normalized()).dot(shin.global_basis.y.normalized()) < 0.86 or absf(shin.global_basis.y.normalized().y) < 0.6:
		return
	var across := (body.by_name["RightUpLeg"] as PhysicalBone3D).global_position - (body.by_name["LeftUpLeg"] as PhysicalBone3D).global_position
	var ahead := Vector3.UP.cross(across.normalized())
	var s := body.lt.scale
	shin.linear_velocity += ahead * 1.7 * s
	thigh.linear_velocity += (ahead * 0.6 + Vector3.DOWN * 0.5) * s
	(body.by_name["Hips"] as PhysicalBone3D).linear_velocity += Vector3.DOWN * 0.8 * s

## Down on his knees and still upright: the trunk goes over the way it leans already.
func _topple(hips: PhysicalBone3D) -> void:
	var chest := body.by_name["Spine2"] as PhysicalBone3D
	var line := chest.global_position - hips.global_position
	if line.normalized().y < 0.7:
		return
	var lean := line.slide(Vector3.UP)
	lean = (lean.normalized() * minf(lean.length() * 8.0, 1.0) + _way * 0.5).normalized()
	for nm: String in ["Spine2", "Neck", "Head", "Spine"]:
		(body.by_name[nm] as PhysicalBone3D).linear_velocity += lean * (1.5 if nm != "Spine" else 0.7) * body.lt.scale

## On his knees with the face on the floor: nobody dies like that. The pelvis goes over to one side.
func _tip_over(hips: PhysicalBone3D) -> void:
	var head := (body.by_name["Head"] as PhysicalBone3D).global_position
	if hips.global_position.y - head.y < 0.12 or body._ray(hips.global_position, Vector3.DOWN, 0.55).is_empty():
		return
	var side := (hips.global_position - head).slide(Vector3.UP).normalized().cross(Vector3.UP) * (1.0 if _luck.randf() < 0.5 else -1.0)
	for nm: String in ["Hips", "LeftUpLeg", "RightUpLeg", "Spine"]:
		if not body.gone.has(nm):
			(body.by_name[nm] as PhysicalBone3D).linear_velocity += side * (1.9 if nm != "Spine" else 0.9) * body.lt.scale

func _nearest(point: Vector3) -> String:
	var best := "Spine2"
	var least := INF
	for nm: String in body.by_name:
		var d := (body.by_name[nm] as PhysicalBone3D).global_position.distance_squared_to(point)
		if d < least:
			least = d
			best = nm
	return best

## `push` in kg m/s along the shot. The struck bone takes what it can, the rest carries the whole body. Nothing is lost, nothing added.
func strike(bone: String, point: Vector3, dir: Vector3, push: float) -> void:
	if dir.is_zero_approx() or not dir.is_finite() or not point.is_finite() or push <= 0.0:
		return
	wake()
	if balance != null and age > 0.02:
		balance.hit(bone, point, dir, 14.0 * pow(push / 40.0, 1.0 / 0.6))
		_jerk(bone, dir, push)
		return
	var s := body.lt.scale
	var way := dir.normalized()
	var down := _landed
	if down:
		push *= LYING
		# The floor swallows a shot from above. What comes back lifts the struck part, the rest follows through the joints.
		way = (way.slide(Vector3.UP).normalized() * 0.65 + Vector3.UP * 0.76) if way.y < 0.5 else way
		lying = 0.0
	elif push > 100.0:
		way = (way + Vector3.UP * 0.1).normalized()       # a blast takes the feet off the floor
	var struck := body.by_name[bone] as PhysicalBone3D
	var own := minf(push * 0.72, struck.mass * BONE_SPEED)
	var rest := push - own
	if down:
		# Lying, the struck part has to jump while the body hardly leaves its place. Automatic fire shakes it, or it would fly away.
		own = minf(own * lerpf(1.0, JUMP, smoothstep(0.1, 0.35, age - _hit_at)), struck.mass * BONE_SPEED)
	_hit_at = age
	# As speeds, never as impulses: writing a speed later in the same tick would wipe an impulse out again.
	var arm := (point - struck.global_position).limit_length(0.18)
	struck.linear_velocity += way * own / struck.mass * s
	struck.angular_velocity += (arm.cross(way) * own / (struck.mass * 0.03)).limit_length(9.0) * s
	if rest <= 0.0 or body.is_pinned():
		return
	# Feet stay behind while he still stands, so he goes over instead of sliding off like a statue.
	var share := 1.0 if down else 0.45
	var mass := 0.0
	for pb in body.bones:
		mass += pb.mass * (share if _is_leg(pb) else 1.0)
	for pb in body.bones:
		pb.linear_velocity += way * rest / mass * (share if _is_leg(pb) else 1.0) * s

static func _is_leg(pb: PhysicalBone3D) -> bool:
	var nm := String(pb.bone_name)
	return nm.ends_with("Leg") or nm.ends_with("Foot")

## Guest of a session: the host's body lies or falls here now (hips, own world). Same shot, same rules, but a pose or a moment apart is enough
## for another way to fall, so the own body is drawn along while it is still moving. Feed it a few times per second from death to rest.
func guide(hips: Vector3) -> void:
	_goal = hips
	_guided = 0.4
	if asleep and (hips - body.hips_pos()).slide(Vector3.UP).length() > 0.45:
		wake()

func _follow(dt: float, s: float) -> void:
	_guided -= dt
	var gap := (_goal - body.hips_pos()).slide(Vector3.UP)
	if gap.length() < 0.06 or gap.length() > 4.0:
		return
	var pull := (gap * GUIDE).limit_length(GUIDE_MOST) * dt * s
	for pb in body.bones:
		pb.linear_velocity += pull

## Blast, boot or hook: the whole body gets this speed (m/s).
func throw(velocity: Vector3, spin: float) -> void:
	wake()
	lying = 0.0
	_landed = false
	_tension = 0.0
	strength.left = 0.0
	for pb in body.bones:
		pb.linear_velocity = velocity * body.lt.scale
		pb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin * body.lt.scale

func wake() -> void:
	_awake.erase(self)
	_awake.append(self)
	_calm = 0.0
	if asleep:
		asleep = false
		_rest(false)
		_lie(false)

func end() -> void:
	if balance != null:
		balance.finish(false)
		balance = null
	_awake.erase(self)

func _rest(on: bool) -> void:
	for pb in body.bones:
		PhysicsServer3D.body_set_state(pb.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, on)

## Only what rests can be fallen over. Bodies in motion pass each other, that is cheap and never gets stuck.
func _lie(on: bool) -> void:
	for nm: String in REST_ON:
		var pb := body.by_name[nm] as PhysicalBone3D
		if body.gone.has(nm) or pb.collision_layer == 0:
			continue
		pb.collision_layer = EnemyPhysical.CORPSE_LAYER | (REST if on else 0)
	for pb in body.bones:
		if pb.collision_mask != 0:
			pb.collision_mask = EnemyRig.MASK_RAG | (0 if on else REST)

func _sleep() -> void:
	asleep = true
	strength.left = 0.0      # a shot that wakes the body must not find an arm that still reaches
	_awake.erase(self)
	for pb in body.bones:
		pb.linear_velocity = Vector3.ZERO
		pb.angular_velocity = Vector3.ZERO
	_lie(true)
	_rest(true)

func _hold() -> void:
	var s2 := body.lt.scale * body.lt.scale
	var k := _tension
	var t := age - _blank
	var trunk := lerpf(LIMP, TRUNK, k * (1.0 - smoothstep(0.1, TRUNK_TIME, t)))
	var weak := lerpf(LIMP, LEGS, _stiff * (1.0 - smoothstep(0.0, FIRST_LEG + _blank * 0.45, t + _blank * 0.45)))
	var strong := lerpf(LIMP, LEGS, _stiff * (1.0 - smoothstep(0.1, OTHER_LEG, t)))
	body.joints.hold(trunk * s2, (weak if _first == "Left" else strong) * s2, (strong if _first == "Left" else weak) * s2, minf(ARMS, trunk) * s2)

func tick(delta: float) -> void:
	var hips := body.by_name["Hips"] as PhysicalBone3D
	if asleep:
		if PhysicsServer3D.body_get_state(hips.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING):
			return
		wake()           # something moved it: a lift, a blast, a door
	var s := body.lt.scale
	var dt := delta * s
	var r := s / maxf(_last, 0.001)
	var changed := absf(r - 1.0) > 0.0001
	_last = s
	age += dt
	_tick += 1
	if balance != null:
		balance.tick(delta)
		_blank = age
		if balance.done:
			_first = balance.weak
			_way = balance.fall if not balance.fall.is_zero_approx() else _way
			_owed = Vector3.UP.cross(_way) * (1.4 if _way.dot(body.torso_basis().z) > 0.4 else 0.5) + Vector3.UP * _luck.randf_range(-1.6, 1.6)
			strength.start(REACH if _awake.size() <= MOST else 0.15, balance.speed)
			strength.trunk = Vector3.ZERO
			strength.plan = {_first: Strength.Do.FLOOR, ("Right" if _first == "Left" else "Left"): Strength.Do.WIDE}
			balance = null
			_hold()
	elif not _owed.is_zero_approx():
		_turn_trunk(_owed)
		_owed = Vector3.ZERO
	if balance == null and _folds < GIVE_WAY.size() and age - _blank * (0.6 if _folds == 0 else 1.0) >= GIVE_WAY[_folds]:
		_fold(_first if _folds % 2 == 0 else ("Right" if _first == "Left" else "Left"))
		_folds += 1
		if _folds >= 3:
			_topple(hips)
	if balance == null and _bow and age - _blank > 0.75:
		_bow = false
		_tip_over(hips)
	if balance == null and (changed or _tick % 3 == 0 and age < TRUNK_TIME + _blank + 0.1):
		_hold()
	if _tick % 2 == 0 or age < delta * 2.0:
		body.floor_near = not body._ray(hips.global_position, Vector3.DOWN, 0.4).is_empty()
	lying = lying + dt if body.floor_near else 0.0
	_landed = _landed or lying > 0.12
	var down := smoothstep(0.1, 0.5, lying)
	var line := lerpf(0.05, 1.6, down)
	var turn := lerpf(0.9, 5.0, down)
	if body.is_pinned():
		body._pin_age += dt
		line = lerpf(1.0, 5.0, smoothstep(0.06, 0.55, body._pin_age))
		turn = line
	for pb in body.bones:
		if changed:
			pb.linear_velocity *= r
			pb.angular_velocity *= r
		pb.gravity_scale = body.cfg.ragdoll_gravity * s * s
		pb.linear_damp = line * s
		pb.angular_damp = turn * s
	if balance == null:
		strength.tick(body, delta)
	if _guided > 0.0:
		_follow(dt, s)
	if body.finish_left > 0.0:
		body._finish_motion(dt, s, hips)
		return
	_settle(dt, hips, s)

func _settle(dt: float, hips: PhysicalBone3D, s: float) -> void:
	if _landed:
		strength.left = minf(strength.left, 0.12)      # on the floor the arms let go as well
	if body.is_pinned() or lying < 0.25 or strength.left > 0.0:
		_calm = 0.0
		return
	var fastest := 0.0
	for nm: String in ["Hips", "Spine2", "Head", "LeftLeg", "RightLeg", "LeftForeArm", "RightForeArm"]:
		fastest = maxf(fastest, (body.by_name[nm] as PhysicalBone3D).linear_velocity.length_squared())
	_calm = _calm + dt if fastest < CALM * CALM * s * s else 0.0
	# Too many at once: the oldest one that already lies stops first.
	var crowded: bool = _awake.size() > MOST and _awake[0] == self and hips.linear_velocity.length() < 1.0 * s
	if _calm > CALM_TIME or crowded:
		_sleep()
