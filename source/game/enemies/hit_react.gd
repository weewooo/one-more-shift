extends RefCounted
## Plays the authored poses of hit_poses.gd for a body that is shot, on top of whatever pose the gait has just written. The root is never
## touched, so nobody is moved by a shot. Two uses:
##  - near the player struggle.gd takes the result as the goal of a physical body with weak muscles (the normal case);
##  - far away, on stairs of the budget, for shield bearers, crawlers and missing limbs apply() lays it on the skeleton itself.
## Every new hit starts from the pose he is in and keeps a part of it, so hits add up. Trunk first, head and arms a little later.
## Angles are rotation vectors in body space (x right, y up, z back; rad), lengths in metres, all time is the owner's own.

const Poses := preload("res://game/enemies/hit_poses.gd")
enum { HIPS, SPINE, CHEST, NECK, HEAD, PELVIS, L_FOOT, R_FOOT, KNEES, L_HAND, L_ARM, R_HAND, R_ARM, COUNT }
const TRUNK := 5
const NAMES: Array[String] = ["Hips", "Spine", "Spine2", "Neck", "Head"]
const LEGS := [["LeftUpLeg", "LeftLeg", "LeftFoot"], ["RightUpLeg", "RightLeg", "RightFoot"]]
const ARMS := [["LeftArm", "LeftForeArm", "LeftHand"], ["RightArm", "RightForeArm", "RightHand"]]
const LAG: Array[float] = [0.0, 0.0, 0.012, 0.03, 0.045, 0.0, 0.0, 0.03, 0.0, 0.05, 0.05, 0.065, 0.065]
const LIMIT: Array[float] = [0.85, 0.72, 0.72, 0.6, 0.72]
const KEEP: Array[float] = [0.6, 0.4, 0.2, 0.1, 0.0]      ## share of the old pose that is still in each key of the new clip

static var _luck := RandomNumberGenerator.new()

var infected := false
var heavy := 1.0                ## > 1: bosses and armoured men give way less
var low := false                ## crawling: only the upper body moves, the rest lies on the floor
var armed := false              ## the right hand keeps the gun
var walking := false
var hits := 0
var angle: Array[Vector3] = []  ## what is on the trunk joints right now
var pose: Array[Vector3] = []   ## all channels right now
var stretch := 1.0              ## > 1: the way back up takes longer
var wound := -1                 ## bone the hand goes to
var wound_at := Vector3.ZERO    ## in that bone's space
var side := 1.0                 ## struck side: 1 right, -1 left
var driven := false             ## struggle.gd writes the channels, no clip runs
var strain := 0.0               ## 0..1 how much he has taken in the last moments
var shaken := 0.0               ## 1..0 on his feet again, but not himself yet: bent, slow, no aim
var _left := 0.0                ## s of that
var _span := 1.0
var _from: Array[Vector3] = []
var _keys: Array = []           ## [[time, channels], ...]
var _t := 9.0
var _end := 0.0
var _since := 9.0
var _lift := [0.0, 0.0]
var _bone: Array[int] = []
var _leg := [[], []]
var _arm := [[], []]
var _body: Node3D
## Nobody dances for his balance: a blow runs through the body once like through a rope and is gone, the legs walk on.
## Every joint of the trunk and the pelvis is a spring (turn, speed), the bullet gives it speed, hits add up. See shove().
var _turns: Array[Vector3] = []
var _spins: Array[Vector3] = []
var _drag := 0.0                ## share of his own speed the last blow takes
const SPRING: Array[float] = [10.0, 11.0, 11.0, 13.0, 12.0, 11.0]      ## 1/s: hips, spine, chest, neck, head, pelvis
const DAMP := 0.55              ## of critical: one small swing past the middle, then quiet
const SPIN_MOST := 17.0         ## rad/s
const BLOW := {                 ## struck region -> rad/s about [hips, spine, chest, neck, head] the way the bullet goes
	&"head": [0.6, 1.6, 3.2, 8.0, 14.0], &"torso": [1.6, 4.6, 8.0, -3.0, -5.0], &"hips": [-2.6, -5.0, -4.5, 2.0, -3.0],
	&"legs": [-2.2, -4.0, -3.0, 1.5, 2.5], &"l_arm": [0.6, 1.8, 3.0, 0.0, -1.5], &"r_arm": [0.6, 1.8, 3.0, 0.0, -1.5]}
const TWIST := {&"head": [0.0, 1.0, 3.0, 4.0, 5.0], &"torso": [1.5, 4.0, 6.0, -2.0, -3.0], &"hips": [4.0, 2.0, -2.0, 0.0, 0.0],
	&"legs": [4.0, 0.0, -2.0, 0.0, 0.0], &"l_arm": [2.0, 6.0, 11.0, -3.0, -6.0], &"r_arm": [2.0, 6.0, 11.0, -3.0, -6.0]}
const DRAG := {&"head": 0.72, &"torso": 0.6, &"hips": 0.68, &"legs": 0.72, &"l_arm": 0.4, &"r_arm": 0.4}
const SHOVED := 0.75            ## s until he has his own pace back
## What a man does on top of it when he is hit in the head and lives, never the same twice running. A shot arm or belly: always HAND.
enum Head { SNAP, HAND, STEP }
const HEAD_TIME: Array[float] = [0.0, 0.95, 0.55]
static var _last_head := Head.SNAP
var _head := Head.SNAP
var _head_t := 9.0

func setup(sk: Skeleton3D, body: Node3D = null) -> void:
	_body = body
	for i in TRUNK:
		_bone.append(sk.find_bone(EnemyRig.P + NAMES[i]))
		angle.append(Vector3.ZERO)
	pose = _none()
	_from = _none()
	for s in 2:
		for nm: String in LEGS[s]:
			_leg[s].append(sk.find_bone(EnemyRig.P + nm))
		for nm: String in ARMS[s]:
			_arm[s].append(sk.find_bone(EnemyRig.P + nm))

static func _none() -> Array[Vector3]:
	var out: Array[Vector3] = []
	out.resize(COUNT)
	return out

func reset() -> void:
	pose = _none()
	_from = _none()
	for i in TRUNK:
		angle[i] = Vector3.ZERO
	_keys = []
	_t = 9.0
	_since = 9.0
	strain = 0.0
	stretch = 1.0
	shaken = 0.0
	_left = 0.0
	driven = false
	wound = -1
	_lift = [0.0, 0.0]
	_turns = []
	_spins = []
	_drag = 0.0
	_head = Head.SNAP
	_head_t = 9.0

## The body is his own again, only the wound is remembered: the hand goes there once he stands.
func let_go() -> void:
	var was := [wound, wound_at, side]
	reset()
	wound = was[0]
	wound_at = was[1]
	side = was[2]

func active() -> bool:
	return driven or not _keys.is_empty()

## Share of its own walking speed the body keeps right now: he stumbles on, folded.
func pace() -> float:
	if not _turns.is_empty():
		return 1.0 - _drag * shaken / heavy
	return 1.0 - maxf((0.4 if infected else 0.6) * upset(), (0.25 if infected else 0.65) * shaken) / heavy

## A bullet in a living body: the struck part snaps the way of the shot, the rest follows weaker, everything swings home while he walks.
func shove(sk: Skeleton3D, bone: String, point: Vector3, dir: Vector3, push: float) -> void:
	if dir.is_zero_approx() or not point.is_finite():
		return
	hits += 1
	if _turns.is_empty():
		reset()
		for i in SPRING.size():
			_turns.append(Vector3.ZERO)
			_spins.append(Vector3.ZERO)
	driven = true
	var region := EnemyLook.region_of(bone)
	var frame := _frame(sk)
	var into := frame.inverse() * sk.global_basis.orthonormalized().inverse()
	var way := into * dir.normalized()
	var at := frame.inverse() * (sk.global_transform.affine_inverse() * point - sk.get_bone_global_pose(_bone[CHEST]).origin)
	var out := clampf(at.x / 0.16, -1.0, 1.0)
	if bone.begins_with("Left") or bone.begins_with("Right"):
		out = -1.0 if bone.begins_with("Left") else 1.0
	elif absf(out) < 0.25:      # nobody is hit exactly in the middle
		out = _luck.randf_range(-0.6, 0.6)
	side = 1.0 if out > 0.0 else -1.0
	var strength := clampf(felt(push) / 14.0, 0.7, 1.7) * _luck.randf_range(0.9, 1.1) / heavy * (1.0 if infected else 1.4)      # a man feels it
	var over := Vector3.UP.cross(way)
	var about := Vector3(0, -out, 0) * way.z
	for i in TRUNK:
		_spins[i] = (_spins[i] + (over * float(BLOW[region][i]) + about * float(TWIST[region][i])) * strength).limit_length(SPIN_MOST)
	var flat := way.slide(Vector3.UP)
	var give: float = {&"head": 0.5, &"torso": 0.8, &"hips": 1.5, &"legs": 0.7}.get(region, 0.4)
	_spins[PELVIS] = (_spins[PELVIS] + (flat * give + Vector3.DOWN * (1.7 if region == &"legs" else 0.6)) * strength).limit_length(3.0)
	if region == &"legs":      # the pelvis drops over the leg that gives way
		_spins[HIPS] += Vector3(0, 0, -out * 4.0) * strength
	if not infected:
		wound = sk.find_bone(EnemyRig.P + bone)
		if wound >= 0:
			wound_at = sk.get_bone_global_pose(wound).affine_inverse() * (sk.global_transform.affine_inverse() * point)
		if region == &"head" and _head_t >= HEAD_TIME[_head]:
			var may: Array = [Head.SNAP, Head.HAND, Head.STEP].filter(func(k: int) -> bool: return k != _last_head and not (k == Head.STEP and (walking or low)))
			_head = may[_luck.randi() % may.size()]
			_last_head = _head
			_head_t = 0.0
		elif (region in [&"l_arm", &"r_arm"] or bone in ["Hips", "Spine"]) and _head_t >= HEAD_TIME[_head]:      # a hand goes to a shot arm or belly
			_head = Head.HAND
			_head_t = 0.0
	_drag = clampf(maxf(_drag * shaken, float(DRAG[region]) * clampf(strength, 0.8, 1.2)), 0.0, 0.85)
	_span = SHOVED * (1.2 if region in [&"head", &"legs"] else 1.0)
	_left = _span
	shaken = 1.0

func _swing(dt: float) -> void:
	var most := 0.0
	# In small steps: a far body gets one update for several ticks, and a spring must not blow up over them.
	var n := maxi(1, ceili(dt / 0.012))
	var h := dt / n
	for i in SPRING.size():
		var w := SPRING[i]
		for k in n:
			_spins[i] += (-_turns[i] * w * w - _spins[i] * 2.0 * DAMP * w) * h
			_turns[i] += _spins[i] * h
		if i < TRUNK:
			_turns[i] = _turns[i].limit_length(LIMIT[i])
			angle[i] = _turns[i]
		else:
			_turns[i] = _turns[i].limit_length(0.16)
		pose[i] = _turns[i]
		most = maxf(most, _turns[i].length() + _spins[i].length() * 0.05)
	_head_t += dt
	if _head_t < HEAD_TIME[_head]:
		_answer_head(_head_t)
	else:
		_head = Head.SNAP
		pose[L_ARM] = Vector3.ZERO
		pose[R_ARM] = Vector3.ZERO
		pose[L_FOOT] = Vector3.ZERO
		pose[R_FOOT] = Vector3.ZERO
		if most < 0.012 and _left <= 0.0:
			reset()

## A free hand goes up to the wound, or one foot steps out under him and comes back.
func _answer_head(t: float) -> void:
	if _head == Head.HAND:
		var hand := hand_for()
		if hand >= 0:
			pose[L_ARM + hand * 2] = Vector3(0.0, 0.95 * smoothstep(0.06, 0.26, t) * (1.0 - smoothstep(0.55, 0.95, t)), 0.0)
	elif _head == Head.STEP:
		var foot := 1 if side < 0.0 else 0      # away from the blow
		var out := smoothstep(0.03, 0.17, t) * (1.0 - smoothstep(0.35, 0.55, t))
		var lift := sin(PI * clampf(t / 0.18, 0.0, 1.0)) + sin(PI * clampf((t - 0.34) / 0.21, 0.0, 1.0))
		pose[L_FOOT + foot] = Vector3((0.17 if foot == 1 else -0.17) * out, 0.07 * lift, 0.14 * out)
		pose[PELVIS] += Vector3((0.07 if foot == 1 else -0.07), -0.05, 0.05) * out

func weaken() -> void:
	strain = minf(1.0, strain + 0.25)

## He has caught himself or got up. For `seconds` he is still bent over the wound, straightens up unevenly and takes his time with the gun.
func shake(seconds: float, much: float) -> void:
	_from = _none()
	_keys = []
	_since = 0.0
	_t = 0.0
	driven = false
	_turns = []
	var hand := hand_for() if wound >= 0 and not infected else -1
	var amount := much * _luck.randf_range(0.8, 1.2) / heavy * (0.75 if infected else 1.0)
	var lean := _luck.randf_range(-1.0, 1.0)
	for k in Poses.AFTER.size():
		var goal := _place(Poses.AFTER[k].slice(1), side, amount)
		goal[HIPS].z += lean * 0.05 * amount * float(1 - k)
		goal[CHEST].y += lean * 0.10 * amount * float(1 - k)
		if hand >= 0:
			goal[L_ARM + hand * 2] = Vector3(0.0, [0.9, 0.75, 0.0][k], 0.0)
		_keys.append([float(Poses.AFTER[k][0]) * seconds, goal])
	_from = (_keys[0][1] as Array[Vector3]).duplicate()      # at once: hit_after.gd carries him there from where he was
	_left = seconds
	_span = maxf(seconds, 0.01)
	shaken = 1.0

## 0..1 how much the body belongs to the pain instead of the aim.
func upset() -> float:
	return clampf((angle[HIPS].length() + angle[SPINE].length() + angle[CHEST].length()) * 1.1, 0.0, 1.0)

## Push the body can feel: a revolver must not look ten times as hard as a submachine gun.
static func felt(push: float) -> float:
	return 14.0 * pow(maxf(push, 0.1) / 14.0, 0.45)

func _frame(sk: Skeleton3D) -> Basis:
	return sk.global_basis.orthonormalized().inverse() * (_body.global_basis.orthonormalized() if _body != null else Basis(Vector3.UP, PI))

## One bullet, or all pellets of one shot. `bone` without prefix, `point` and `dir` in the world, `push` see bullet_push.gd.
func strike(sk: Skeleton3D, bone: String, point: Vector3, dir: Vector3, push: float) -> void:
	if dir.is_zero_approx() or not point.is_finite():
		return
	hits += 1
	_turns = []
	driven = false
	var quick := _since < 0.13 and _t < 0.6      # automatic fire: he does not start again with every round, he goes deeper and is shaken
	_since = 0.0
	strain = minf(1.0, strain + clampf(push / 60.0, 0.12, 0.6))
	var to_sk := sk.global_transform.affine_inverse()
	var frame := _frame(sk)
	var at := frame.inverse() * (to_sk * point)
	var middle := frame.inverse() * sk.get_bone_global_pose(_bone[CHEST]).origin
	var out := at.x - middle.x
	if bone.begins_with("Left") or bone.begins_with("Right"):
		side = -1.0 if bone.begins_with("Left") else 1.0
	elif absf(out) > 0.05:
		side = signf(out)
	elif not quick:
		side = -side if _luck.randf() < 0.65 else side
	var way := (_body.global_basis.orthonormalized().inverse() * dir.normalized()) if _body != null else dir.normalized()
	wound = sk.find_bone(EnemyRig.P + bone)
	if wound >= 0:
		wound_at = sk.get_bone_global_pose(wound).affine_inverse() * (to_sk * point)
	var amount := 0.6 * clampf(felt(push) / 14.0, 0.75, 1.2) * (0.8 + 0.3 * strain) / heavy * _luck.randf_range(0.92, 1.08) * (0.9 if infected else 1.0)
	if quick:
		var shake := Vector3(0, side * 0.1, 0) + Vector3(_luck.randf_range(-0.06, 0.06), _luck.randf_range(-0.05, 0.05), _luck.randf_range(-0.06, 0.06))
		for i in COUNT:
			_from[i] = pose[i] + (shake if i in [SPINE, CHEST, NECK] else (shake * -1.6 if i == HEAD else Vector3.ZERO))
		_t = 0.02
		return
	play(Poses.of(EnemyLook.region_of(bone), bone, way.z < -0.45), amount)
	_left = _keys[-1][0]
	_span = _left
	shaken = 1.0

## Starts a clip from the pose he is in.
func play(clip: Array, amount: float) -> void:
	_from = pose.duplicate()
	_keys = []
	var luck := _luck.randf_range(0.92, 1.1)
	for k in clip.size():
		var goal := _place(clip[k].slice(1), side, amount)
		var keep: float = KEEP[mini(k, KEEP.size() - 1)] if k < clip.size() - 1 else 0.0
		for i in L_FOOT:
			goal[i] += _from[i] * keep
			if i < TRUNK:
				goal[i] = goal[i].limit_length(LIMIT[i])
		var t: float = clip[k][0]
		if k > 1:
			t = float(clip[1][0]) + (t - float(clip[1][0])) * stretch * luck
		_keys.append([t, goal])
	_t = 0.0

## For struggle.gd: remembers the wound of a physical body.
func mark(sk: Skeleton3D, bone: String, point: Vector3) -> void:
	hits += 1
	wound = sk.find_bone(EnemyRig.P + bone)
	var real := (_body.get("physical") as EnemyPhysical) if _body != null else null
	if real == null or not real.by_name.has(bone):
		return
	wound_at = (real.by_name[bone] as PhysicalBone3D).global_transform.affine_inverse() * point
	var out := (real.torso_basis().inverse() * (point - (real.by_name["Spine2"] as PhysicalBone3D).global_position)).x
	side = signf(out) if absf(out) > 0.03 else side

## 0 left, 1 right, -1 none: the hand that can reach the wound and is free.
func hand_for() -> int:
	var nm := Poses.name_of(wound, _bone, _arm, _leg)
	if nm < 0:
		return 0 if armed or side < 0.0 else 1
	return -1 if armed and nm == 0 else 1 - nm

static func _place(key: Array, s: float, amount: float) -> Array[Vector3]:
	var out := _none()
	for i in TRUNK:
		var v: Vector3 = key[i] * amount
		out[i] = Vector3(-deg_to_rad(v.x), -deg_to_rad(v.y) * s, -deg_to_rad(v.z) * s)
	var p: Vector3 = key[5] * 0.01 * amount
	out[PELVIS] = Vector3(p.x * s, -p.y, p.z)
	var struck := 1 if s > 0.0 else 0
	for k in 2:
		var which := struck if k == 0 else 1 - struck
		var o := 1.0 if which == 1 else -1.0
		var f: Vector3 = key[6 + k] * 0.01
		out[L_FOOT + which] = Vector3(f.x * o, f.y, -f.z)
		var h: Vector3 = key[9 + k * 2]
		out[L_HAND + which * 2] = Vector3(h.x * o, h.y, -h.z)
		out[L_ARM + which * 2] = key[10 + k * 2]
	var knees: Vector3 = key[8]
	out[KNEES] = Vector3(knees.y if struck == 1 else knees.x, knees.x if struck == 1 else knees.y, 0.0) * (PI / 180.0)
	return out

func step(dt: float) -> void:
	if _left > 0.0:
		_left = maxf(0.0, _left - dt)
		shaken = smoothstep(0.0, 0.8, _left / _span)
	if not _turns.is_empty() and dt > 0.0:
		_swing(dt)
		return
	if _keys.is_empty() or dt <= 0.0:
		strain = maxf(0.0, strain - dt * 0.7)
		return
	_t += dt
	_since += dt
	if _since > 0.3:
		strain = maxf(0.0, strain - dt * 0.7)
	var last: float = _keys[-1][0]
	if _t > last + 0.08:
		reset()
		return
	for i in COUNT:
		var was := pose[i]
		pose[i] = _at(i, _t - LAG[i])
		if i in [L_FOOT, R_FOOT]:
			_lift[i - L_FOOT] = minf(0.06, (pose[i] - was).length() / dt * 0.05)
	for i in TRUNK:
		angle[i] = pose[i]

func _at(i: int, t: float) -> Vector3:
	if t <= 0.0:
		return _from[i]
	var before: Vector3 = _from[i]
	var t0 := 0.0
	for k in _keys.size():
		var t1: float = _keys[k][0]
		var goal: Vector3 = _keys[k][1][i]
		if t < t1:
			var u := (t - t0) / maxf(t1 - t0, 0.001)
			return before.lerp(goal, 1.0 - (1.0 - u) * (1.0 - u) if k == 0 else smoothstep(0.0, 1.0, u))
		before = goal
		t0 = t1
	return before

## Trunk, pelvis and legs. Call after the pose of this frame is written. `feet`: ankles in skeleton space when somebody else places them.
func apply(sk: Skeleton3D, feet := []) -> void:
	if _keys.is_empty() and feet.is_empty() and _turns.is_empty():
		return
	var frame := _frame(sk)
	var own := not feet.is_empty()
	var legs := not low
	if legs and not own:
		for s in 2:
			var foot := sk.get_bone_global_pose(_leg[s][2])
			foot.origin += frame * (pose[L_FOOT + s] * (0.5 if walking else 1.0) + Vector3.UP * float(_lift[s]))
			feet.append(foot)
	if legs:
		var p := sk.get_bone_parent(_bone[HIPS])
		var shift := frame * pose[PELVIS]
		if p >= 0:
			shift = sk.get_bone_global_pose(p).basis.inverse() * shift
		sk.set_bone_pose_position(_bone[HIPS], sk.get_bone_pose_position(_bone[HIPS]) + shift)
		_turn(sk, HIPS, frame)
		_turn(sk, SPINE, frame)
	_turn(sk, CHEST, frame)
	if legs:
		for s in 2:
			var out := frame * Vector3(1.0 if s == 1 else -1.0, 0, 0)
			_plant(sk, _leg[s], feet[s], out * sin(pose[KNEES].y if s == 1 else pose[KNEES].x), frame * Vector3.FORWARD)

## Neck and head on their own: soldiers level the head after everything else.
func apply_head(sk: Skeleton3D) -> void:
	if not active():
		return
	var frame := _frame(sk)
	_turn(sk, NECK, frame)
	_turn(sk, HEAD, frame)

## Arms last. `gun` = the right hand keeps holding a gun that the caller places itself.
func apply_arms(sk: Skeleton3D, gun := false) -> void:
	if not active():
		return
	var frame := _frame(sk)
	for s in 2:
		if s == 1 and gun:
			continue
		var share := pose[L_ARM + s * 2]
		var w := clampf(share.x + share.y, 0.0, 1.0)
		if w < 0.01 or _arm[s][2] < 0:
			continue
		var shoulder := sk.get_bone_global_pose(_arm[s][0]).origin
		var elbow := sk.get_bone_global_pose(_arm[s][1]).origin
		var hand := sk.get_bone_global_pose(_arm[s][2])
		var reach := shoulder.distance_to(elbow) + elbow.distance_to(hand.origin)
		var o := 1.0 if s == 1 else -1.0
		var away := pose[L_HAND + s * 2]
		if s == 1 and armed:
			away.y = minf(away.y, -0.1)      # the barrel never swings up
			share = Vector3(share.x, 0, 0)
			w = share.x
			if w < 0.01:
				continue
		var goal := shoulder + frame * away * reach
		var wrist := hand.basis.orthonormalized()
		if share.y > 0.01 and wound >= 0:
			var at := sk.get_bone_global_pose(wound) * wound_at
			# The palm lies on the wound, fingers across the body, the wrist beside it.
			var across := frame * Vector3(-o, 0.25, 0)
			goal = goal.lerp(at + frame * Vector3(o * 0.075, -0.01, -0.03) , share.y / w)
			wrist = wrist.slerp(Basis(Quaternion(wrist.y, across.normalized())) * wrist, share.y)      # not share.y / w: the palm must turn back while the hand leaves
		goal = hand.origin.lerp(goal, w)
		var pole := shoulder + frame * Vector3(o * 0.22, -0.2, 0.12)
		var from := shoulder.distance_to(elbow)
		var joint := EnemyFootIK.solve_knee(shoulder, elbow.lerp(pole, w), goal, from, elbow.distance_to(hand.origin))
		_aim(sk, _arm[s][0], elbow - shoulder, joint - shoulder)
		elbow = sk.get_bone_global_pose(_arm[s][1]).origin
		_aim(sk, _arm[s][1], sk.get_bone_global_pose(_arm[s][2]).origin - elbow, goal - elbow)
		if share.y > 0.01:
			var fore := sk.get_bone_global_pose(_arm[s][1]).basis.orthonormalized()
			sk.set_bone_pose_rotation(_arm[s][2], (fore.transposed() * wrist).get_rotation_quaternion())

static func _aim(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.length_squared() > 1e-8 and to.length_squared() > 1e-8:
		_rotate(sk, bone, Quaternion(from.normalized(), to.normalized()))

func _turn(sk: Skeleton3D, i: int, frame: Basis) -> void:
	var size := pose[i].length()
	if size < 0.002 or _bone[i] < 0:
		return
	_rotate(sk, _bone[i], Quaternion((frame * pose[i] / size).normalized(), size))

static func _rotate(sk: Skeleton3D, bone: int, turn: Quaternion) -> void:
	var p := sk.get_bone_parent(bone)
	if p >= 0:
		var base := sk.get_bone_global_pose(p).basis.get_rotation_quaternion()
		turn = base.inverse() * turn * base
	sk.set_bone_pose_rotation(bone, turn * sk.get_bone_pose_rotation(bone))

## Thigh and shin bend so that the ankle is at `foot`, knee ahead and `out`.
static func _plant(sk: Skeleton3D, leg: Array, foot: Transform3D, out: Vector3, ahead: Vector3) -> void:
	var a := sk.get_bone_global_pose(leg[0]).origin
	var b := sk.get_bone_global_pose(leg[1]).origin
	var c := sk.get_bone_global_pose(leg[2]).origin
	var upper := a.distance_to(b)
	var lower := b.distance_to(c)
	var line := foot.origin - a
	var reach := clampf(line.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.998)
	line = line.normalized()
	# The knee keeps pointing where it points now, a straight leg bends ahead.
	var bow := (b - a).slide(line)
	bow = (bow.normalized() * clampf(bow.length() / 0.05, 0.0, 1.0) + ahead * 0.6 + out).slide(line).normalized()
	var along := (upper * upper - lower * lower + reach * reach) / (2.0 * reach)
	var knee := a + line * along + bow * sqrt(maxf(0.0, upper * upper - along * along))
	_aim(sk, leg[0], b - a, knee - a)
	b = sk.get_bone_global_pose(leg[1]).origin
	c = sk.get_bone_global_pose(leg[2]).origin
	_aim(sk, leg[1], c - b, a + line * reach - b)
	var p := sk.get_bone_global_pose(leg[1]).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(leg[2], p.inverse() * foot.basis.get_rotation_quaternion())
