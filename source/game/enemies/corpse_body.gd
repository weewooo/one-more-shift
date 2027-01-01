extends RefCounted
## A dead body: it takes over the pose and the speed of the living one in the same tick, gets the push of the bullet at the struck bone and
## from then on is weight, joints and friction, no animation. Bullets into the body go on pushing it.
## For half a second the last strength fades: a friction in the joints that goes out of one leg first, then the other, then the trunk, and
## arms that reach for the wound, for balance and for the floor (last_strength.gd). After that nothing drives the body ever again.
## One object per life, made by EnemyPhysical.die() and dropped by EnemyPhysical.stop(), which is the only reset a pooled body needs.

const Joints := preload("res://game/enemies/rag_joints.gd")
const Push := preload("res://game/data/enemies/bullet_push.gd")
const HeadFalls := preload("res://game/enemies/head_falls.gd")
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
## How long his legs still carry him after a deadly hit in the body, s from to. He does not fight for his balance, he only takes a moment to
## go down (owner, 2026-12-31: "die versuchen sich aufrechtzuerhalten, sieht aus, als hätten sie einen Anfall"). A shot in the head: head_falls.gd.
## The infected drop in the tick of the shot (owner, 2026-12-30: "kurz Standbild und dann fallen sie erst um").
const STANDS := {&"light": Vector2(0.08, 0.45), &"runner": Vector2(0.04, 0.14), &"heavy": Vector2(0.0, 0.05), &"blast": Vector2(0.0, 0.0)}
const RUNS := 2.9               ## m/s from which a zombie falls over his own speed
const ZOMBIE_TIP := Vector2(0.85, 2.1)      ## rad/s he goes over with, weak and strong gun: the whole body over its feet, the trunk a little ahead
const ZOMBIE_TRUNK := 2.6       ## his spine stays this much stiffer while he falls, or he would fold up backwards at the belt
const HEAD_SPEED := 3.5         ## m/s the head may get from the shot that kills, more would pull the trunk over backwards by the neck
const HEAD_REACH := 0.22        ## s an arm still flies up after a shot in the head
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
var _spine := 1.0
var _yielding := false             ## walking infected, regular body hit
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
var _owed := Vector3.ZERO       ## turn that waits until the legs give way
var strength := Strength.new()
var how := &""                  ## fall after a shot in the head, a key of HeadFalls.LIST
var _fall := {}                 ## that entry, with his own luck in it
var _owed_at := 0.0             ## s, not before
var _bow := true                ## may still be in need of _tip_over()
var _landed := false            ## has come down once, from here on shots find a lying body
var _way := Vector3.ZERO        ## he goes over this way when nothing else decides

func begin(owner_body: EnemyPhysical, info: Dictionary) -> void:
	body = owner_body
	_last = body.lt.scale
	for pb in body.bones:
		pb.collision_layer = EnemyPhysical.CORPSE_LAYER
		pb.collision_mask |= REST
	_awake.append(self)
	var actor := body.get_parent() as Rifleman
	_luck.seed = hash(actor.equipment_seed if actor != null and actor.equipment_seed >= 0 else body.get_instance_id())      # both players see the same fall
	var bone := String(info.get("hit_bone", "")).trim_prefix(EnemyRig.P)
	var shot := info.get("weapon") is WeaponDef
	_first = _weak_side(bone)
	if info.get("source") == "hazard":
		_tension = 0.0
		_stiff = 0.0
	if int(info.get("pellet_hits", 1)) > 3:
		_tension *= 0.4          # nobody keeps his running pose through a shotgun blast
		_stiff *= 0.4
	if actor != null and actor.hunt != null:
		_spine = ZOMBIE_TRUNK
		_tension = maxf(_tension, 0.9) if shot and int(info.get("pellet_hits", 1)) <= 3 else _tension
		body.joints.stiffen_back(body.by_name)
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	var headshot := shot and body.age <= 0.05 and (bone in ["Head", "Neck"] or info.has("zone") and int(info["zone"]) == WeaponDef.Zone.HEAD)
	if headshot and dir.slide(Vector3.UP).length() > 0.1:
		_choose_fall(info, dir)
	# The spine still has joint limits. Release muscle tension before landing
	# so the knees can fold under the pelvis instead of pivoting on both heels.
	_yielding = actor != null and actor.hunt != null and shot and not headshot and body.age <= 0.05 and int(info.get("pellet_hits", 1)) <= 3 and info.get("source") not in ["hazard", "impact", "explosion"]
	if _yielding:
		_spine = 1.35
		_stiff *= 0.55
	_blank = _stands(info)
	_hold()
	_reach_out(info, bone, dir)
	if shot:
		if not body.by_name.has(bone):
			bone = "Spine2"
		var push := Push.dead(info["weapon"]) * maxi(1, int(info.get("pellet_hits", 1)))
		var at: Vector3 = info.get("point", (body.by_name[bone] as PhysicalBone3D).global_position)
		if not _fall.is_empty():
			_go_down()
			strike(bone, at, dir, push)
			return
		if actor != null and actor.hunt != null:
			_drop(dir)
		strike(bone, at, dir, push)
		_tip(dir, push, bone, info.get("point", Vector3.INF))
	elif float(info.get("impulse", 0.0)) > 0.0 and info.has("point"):
		strike(_nearest(info["point"]), info["point"], dir, 14.0 * float(info["impulse"]))

func _right() -> Vector3:
	return ((body.by_name["RightUpLeg"] as PhysicalBone3D).global_position - (body.by_name["LeftUpLeg"] as PhysicalBone3D).global_position).slide(Vector3.UP).normalized()

## Shot in the head: which way down (head_falls.gd), and how this one does it.
func _choose_fall(info: Dictionary, dir: Vector3) -> void:
	var actor := body.get_parent() as Rifleman
	if actor == null:
		return
	_luck.seed = _luck.seed      # from the start again: what was drawn before depends on his step, and the other PC sees another one
	var way := dir.slide(Vector3.UP).normalized()
	var ahead := Vector3.UP.cross(_right())
	var speed := actor.velocity.slide(Vector3.UP).length() / maxf(body.lt.scale, 0.02)
	var hips := (body.by_name["Hips"] as PhysicalBone3D).global_position.y - actor.global_position.y
	var tall := body.skeleton.get_bone_global_rest(body.skeleton.find_bone(EnemyRig.P + "Hips")).origin.y * body.skeleton.global_basis.get_scale().y
	var side := 1.0 if _luck.randf() < 0.5 else -1.0
	# Something beside him that he can lean on or slide down: he goes that way.
	var right := _right()
	var wall := false
	var beside := right * side
	for k in 6:
		var to := beside.rotated(Vector3.UP, k * TAU / 6.0)
		if not body._ray((body.by_name["Hips"] as PhysicalBone3D).global_position, to, 0.8).is_empty():
			beside = to
			side = 1.0 if to.dot(right) > 0.0 else -1.0
			wall = true
			break
	var when := HeadFalls.LOW if actor.injury.legs_lost() > 0 else HeadFalls.stance(speed, hips / maxf(tall, 0.1), wall)
	var gun := HeadFalls.STRONG if int(info.get("pellet_hits", 1)) > 3 or Push.dead(info["weapon"]) > 80.0 else HeadFalls.LIGHT
	var scene := body.get_tree().current_scene
	how = HeadFalls.pick(_luck.seed, when, HeadFalls.side_of(way, ahead), gun, scene.get_instance_id() if scene != null else 0)
	_fall = (HeadFalls.LIST[how] as Dictionary).duplicate(true)
	var tip: Vector3 = _fall["tip"]
	_way = (way * tip.x + ahead * tip.y + beside * (tip.z + _luck.randf_range(-0.2, 0.2))).normalized()
	_fall["rate"] *= _luck.randf_range(0.85, 1.2) * (1.2 if gun == HeadFalls.STRONG else 1.0)
	_fall["yaw"] = float(_fall.get("yaw", 0.0)) * side * _luck.randf_range(0.7, 1.15) + _luck.randf_range(-0.8, 0.8)
	_fall["legs"] *= _luck.randf_range(0.75, 1.3)
	_fall["spine_for"] *= _luck.randf_range(0.85, 1.2)
	_first = "Right" if side > 0.0 else "Left"
	if tip.z < 0.4 and _luck.randf() < 0.5:
		_first = "Left" if _first == "Right" else "Right"
	if _luck.randf() < 0.35:
		(_fall["arms"] as Array).assign([_fall["arms"][1], _fall["arms"][0]])
	body.joints.stiffen_back(body.by_name)

## The start of that fall, as speeds only.
func _go_down() -> void:
	var s := body.lt.scale
	var hips := body.by_name["Hips"] as PhysicalBone3D
	var own := hips.linear_velocity.slide(Vector3.UP)
	var turn := Vector3.UP.cross(_way) * float(_fall["rate"])
	var mast: float = _fall["mast"]
	var base := minf((body.by_name["LeftFoot"] as PhysicalBone3D).global_position.y, (body.by_name["RightFoot"] as PhysicalBone3D).global_position.y)
	var yaw := Vector3.UP * float(_fall["yaw"])
	for pb in body.bones:
		var leg := _is_leg(pb)
		var v := yaw.cross((pb.global_position - hips.global_position).slide(Vector3.UP)) * (0.3 if leg else 1.0)
		v += turn.cross(Vector3.UP * maxf(0.0, pb.global_position.y - base)) * mast
		pb.linear_velocity += v * s - (Vector3.ZERO if leg else own * (1.0 - float(_fall["keep"])))
		pb.angular_velocity += (yaw * (0.3 if leg else 1.0) + turn * mast) * s
	for nm: String in ["Hips", "LeftUpLeg", "RightUpLeg", "Spine"]:
		if not body.gone.has(nm):
			(body.by_name[nm] as PhysicalBone3D).linear_velocity += (Vector3.DOWN * float(_fall.get("sink", 0.0)) + _way * float(_fall.get("seat", 0.0))) * s
	_owed = turn * (1.0 - mast)
	_owed_at = _fall.get("after", 0.0)

## A zombie walks into the shot. It takes the way out of him: the trunk stops, the feet go on, so he goes over the way the bullet went.
## A runner keeps his speed and goes down over it.
func _drop(dir: Vector3) -> void:
	var s := maxf(body.lt.scale, 0.02)
	var own := (body.by_name["Hips"] as PhysicalBone3D).linear_velocity.slide(Vector3.UP) / s
	var flat := dir.slide(Vector3.UP).normalized()
	var against := own.dot(flat)
	if against >= 0.0 or own.length() > RUNS:
		return
	for pb in body.bones:
		pb.linear_velocity -= flat * against * (0.35 if _is_leg(pb) else 0.95) * s

func _stands(info: Dictionary) -> float:
	if not _fall.is_empty() or body.age > 0.05 or info.get("source") in ["hazard", "impact", "explosion", "kick", "slide_kick", "lash"]:
		return 0.0
	var actor := body.get_parent() as Rifleman
	if actor == null or actor.injury.legs_lost() > 0 or actor.hunt != null:
		return 0.0
	var speed := (body.by_name["Hips"] as PhysicalBone3D).linear_velocity.slide(Vector3.UP).length() / maxf(body.lt.scale, 0.02)
	var kind := &"light"
	if int(info.get("pellet_hits", 1)) > 3:
		kind = &"blast"
	elif info.get("weapon") is WeaponDef and Push.dead(info["weapon"]) > 80.0:
		kind = &"heavy"
	elif speed > 2.6:
		kind = &"runner"
	var span: Vector2 = STANDS[kind]
	return _luck.randf_range(span.x, span.y)

## What the arms do depends on where he was hit. Zombies do not care for a wound.
func _reach_out(info: Dictionary, bone: String, dir: Vector3) -> void:
	if info.get("source") in ["hazard", "bleed", "impact"] or body.age > 0.05:
		return                   # already in the air or in a trap
	var speed := (body.by_name["Hips"] as PhysicalBone3D).linear_velocity / maxf(body.lt.scale, 0.02)
	strength.start(REACH + _blank, speed if speed.length() > 0.8 else dir)
	var near := "Left" if _luck.randf() < 0.5 else "Right"
	if bone.begins_with("Left") or bone.begins_with("Right"):
		near = "Left" if bone.begins_with("Left") else "Right"
	var far := "Right" if near == "Left" else "Left"
	strength.lower = near
	if not _fall.is_empty():      # he is out: an arm may fly up, none looks for a wound or for the floor
		strength.start(HEAD_REACH, _way)
		var arms: Array = _fall["arms"]
		strength.plan = {_first: Strength.Do.THROWN if arms[0] else Strength.Do.LIMP, ("Right" if _first == "Left" else "Left"): Strength.Do.THROWN if arms[1] else Strength.Do.LIMP}
		return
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
	if _yielding:
		# One short reflex, then let gravity and contacts decide the pose.
		strength.start(0.38, speed if speed.length() > RUNS else flat)
		strength.trunk_for = 0.16
		strength.lower = _first
		strength.plan[_first] = Strength.Do.FLOOR
	if int(info.get("pellet_hits", 1)) > 3 or info.get("source") == "explosion":
		strength.trunk = Vector3.ZERO
		strength.plan = {near: Strength.Do.THROWN, far: Strength.Do.THROWN}
	elif region == &"head":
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
	var undead: bool = body.get_parent() is Rifleman and (body.get_parent() as Rifleman).hunt != null
	if undead:
		if _yielding:
			amount = clampf(amount * 1.3, ZOMBIE_TIP.x, ZOMBIE_TIP.y)
		else:
			amount = clampf(amount * 1.8, 1.5, maxf(2.6, amount))
	if region == &"head":
		amount = maxf(amount, 1.2)
	elif region in [&"legs", &"hips"] or bone == "Spine":
		amount *= -0.8
	# While he still stands the push only bends him, what brings him down comes when the legs give.
	var later := _blank > 0.15
	_owed = Vector3.UP.cross(flat) * amount * (0.65 if later else 0.0)
	if undead and speed.length() < RUNS:
		var base := (body.by_name["LeftFoot"] as PhysicalBone3D).global_position.lerp((body.by_name["RightFoot"] as PhysicalBone3D).global_position, 0.5).y
		for pb in body.bones:
			# Leave the feet planted. Low hits send the legs away and the
			# upper body forward. A chest hit lets the pelvis sink first.
			if _yielding:
				if _is_leg(pb):
					continue
				var height := maxf(0.0, pb.global_position.y - hips.global_position.y)
				pb.linear_velocity += flat * amount * height * body.lt.scale
			else:
				pb.linear_velocity += flat * absf(amount) * maxf(0.0, pb.global_position.y - base) * 0.75 * body.lt.scale
		amount *= 0.4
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
	var own := minf(push * 0.72, struck.mass * (HEAD_SPEED if not _fall.is_empty() and not down else BONE_SPEED))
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
	if not _fall.is_empty():
		var legs: Vector2 = _fall["legs"]
		var most: float = _fall["spine_for"]
		var back := lerpf(LIMP, TRUNK * float(_fall["spine"]), 1.0 - smoothstep(most * 0.4, most, age))
		var one := lerpf(LIMP, LEGS, 1.0 - smoothstep(legs.x - 0.05, legs.x + 0.03, age))
		var two := lerpf(LIMP, LEGS, 1.0 - smoothstep(legs.y - 0.05, legs.y + 0.03, age))
		body.joints.hold(back * s2, (one if _first == "Left" else two) * s2, (two if _first == "Left" else one) * s2, LIMP * 0.5 * s2)
		return
	var k := _tension
	var t := age - _blank
	var trunk := lerpf(LIMP, TRUNK * _spine, k * (1.0 - smoothstep(0.1, 0.32 if _yielding else TRUNK_TIME, t)))
	var weak := lerpf(LIMP, LEGS, _stiff * (1.0 - smoothstep(0.0, FIRST_LEG + _blank * 0.45, t + _blank * 0.45)))
	var strong := lerpf(LIMP, LEGS, _stiff * (1.0 - smoothstep(0.06 if _yielding else 0.1, 0.19 if _yielding else OTHER_LEG, t)))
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
	if not _owed.is_zero_approx() and age >= _owed_at:
		_turn_trunk(_owed)
		_owed = Vector3.ZERO
	if _folds < GIVE_WAY.size() and age >= _gives(_folds):
		_fold(_first if _folds % 2 == 0 else ("Right" if _first == "Left" else "Left"))
		_folds += 1
		if _folds >= 3:
			_topple(hips)
	if _bow and age - _blank > 0.75:
		_bow = false
		_tip_over(hips)
	if changed or _tick % 3 == 0 and age < TRUNK_TIME + _blank + 0.45:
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
	body.sync_bones(body.cfg.ragdoll_gravity * s * s, line * s, turn * s, r if changed else 1.0)
	strength.tick(body, delta)
	if _guided > 0.0:
		_follow(dt, s)
	if body.finish_left > 0.0:
		body._finish_motion(dt, s, hips)
		return
	_settle(dt, hips, s)

## s at which a knee is pushed in for the n-th time.
func _gives(n: int) -> float:
	if _yielding and n == 1:
		return 0.14
	if _fall.is_empty():
		return GIVE_WAY[n] + _blank * (0.6 if n == 0 else 1.0)
	var legs: Vector2 = _fall["legs"]
	return legs.x if n == 0 else legs.y if n == 1 else maxf(legs.y, float(_fall["spine_for"]) * 0.8) + 0.15 * (n - 1)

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
