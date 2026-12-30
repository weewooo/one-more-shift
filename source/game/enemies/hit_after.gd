extends RefCounted
## The way from a physical body back into the drawn animation, without a visible cut. When his muscles have him again (or he starts to get up)
## the ragdoll ends at once and its last pose goes on as an offset on top of whatever the animation writes: every joint swings home from where it
## really was and with the speed it really had, like a critically damped spring. Trunk, head and arms are slower than hips and legs, so the
## head comes up late and the gun last. His feet stay where they stand and come after one by one, with a step, never sliding.
## Costs no physics. All time is the owner's own.

const Hit := preload("res://game/enemies/hit_react.gd")
## 1/s. About 4 / rate seconds until a joint is home.
const RATE := {"Hips": 8.0, "Spine": 5.5, "Spine1": 5.5, "Spine2": 5.0, "Neck": 6.5, "Head": 6.0, "Shoulder": 4.5, "Arm": 4.0, "ForeArm": 4.0, "Hand": 6.0,
	"UpLeg": 9.0, "Leg": 9.0, "Foot": 9.0, "ToeBase": 10.0}

const STEP := 0.30              ## s one foot needs for its way home
const NEXT := 0.24              ## s after the first one the other foot goes
const LIFT := 0.10              ## m at most
const KEEP := 2.2               ## s it goes on watching for jumps in the animation, see apply()
const SNAP := 15.0              ## rad/s: faster than this no joint turns by itself, that is a jump

var live := false
var age := 0.0
var slow := 1.0                 ## > 1: this one takes longer
var stands := false             ## the feet are placed one by one, else (lying) they swing home like the rest
var _sk: Skeleton3D
var _links := []                ## [bone, rate, captured local turn, spin, offset, last written, last base, hips?]
var _hips := Transform3D.IDENTITY      ## in the world
var _hip_v := Vector3.ZERO      ## m/s, world
var _shift := Vector3.ZERO      ## m, in the space of the hips' parent
var _shift_v := Vector3.ZERO
var _put := Vector3.INF         ## place of the hips written last, and what was there before
var _bare := Vector3.ZERO
var _fresh := false
var _foot: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _start: Array[float] = [0.0, 0.0]
var _legs := []
var _seen := {}                 ## bone -> turn, see watch()

## Takes the body as it hangs there. Call before EnemyPhysical.stop().
func take(body: EnemyPhysical, standing: bool, slower := 1.0) -> void:
	_sk = body.skeleton
	stands = standing
	slow = slower
	age = 0.0
	live = true
	_fresh = true
	_links = []
	_shift = Vector3.ZERO
	_put = Vector3.INF
	var s := maxf(body.lt.scale, 0.02)
	var into := _sk.global_transform.affine_inverse()
	var poses := {}
	var spins := {}
	var real := {}
	for pb in body.bones:
		real[pb.get_bone_id()] = pb
	for b in _sk.get_bone_count():
		var p := _sk.get_bone_parent(b)
		var nm := String(_sk.get_bone_name(b)).trim_prefix(EnemyRig.P)
		var before: Transform3D = poses.get(p, Transform3D.IDENTITY)
		var spun: Vector3 = spins.get(p, Vector3.ZERO)
		if real.has(b):
			var pb: PhysicalBone3D = real[b]
			poses[b] = into * pb.global_transform
			spins[b] = into.basis.orthonormalized() * pb.angular_velocity / s
		else:
			poses[b] = before * _sk.get_bone_pose(b)
			spins[b] = spun
		var kind := nm.trim_prefix("Left").trim_prefix("Right")
		if not RATE.has(kind) or body.gone.has(nm):
			continue
		var frame := before.basis.orthonormalized().inverse()
		var here: Transform3D = poses[b]
		_links.append([b, float(RATE[kind]), (frame * here.basis.orthonormalized()).get_rotation_quaternion(),
				(frame * ((spins[b] as Vector3) - spun)).limit_length(9.0), Vector3.ZERO, Quaternion.IDENTITY, Quaternion.IDENTITY, kind == "Hips"])
	var hips := body.by_name["Hips"] as PhysicalBone3D
	_hips = hips.global_transform
	_hip_v = (hips.linear_velocity / s).limit_length(2.5)
	_find_legs()
	for i in 2:
		_foot[i] = (body.by_name[Hit.LEGS[i][2]] as PhysicalBone3D).global_transform.orthonormalized() if body.by_name.has(Hit.LEGS[i][2]) else _hips
	_start = [-1.0, -1.0]

## Remembers the drawn pose, so that carry() knows how fast everything moves.
func watch(sk: Skeleton3D) -> void:
	_sk = sk
	_seen.clear()
	for b in sk.get_bone_count():
		if RATE.has(String(sk.get_bone_name(b)).trim_prefix(EnemyRig.P).trim_prefix("Left").trim_prefix("Right")):
			_seen[b] = sk.get_bone_pose_rotation(b)
			if String(sk.get_bone_name(b)) == EnemyRig.P + "Hips":
				_hips = sk.global_transform * sk.get_bone_global_pose(b)

## The same way out of a clip instead of a ragdoll: the pose of the last watch() goes over into the next one. `dt` = s since then.
func carry(dt: float, slower := 1.0) -> void:
	if _seen.is_empty():
		return
	var old := _seen.duplicate()
	var stood := _hips.origin
	watch(_sk)
	stands = true
	slow = slower
	age = 0.0
	live = true
	_fresh = true
	_put = Vector3.INF
	_links = []
	_hip_v = ((_hips.origin - stood) / maxf(dt, 0.001)).limit_length(2.0)
	for b: int in _seen:
		var kind := String(_sk.get_bone_name(b)).trim_prefix(EnemyRig.P).trim_prefix("Left").trim_prefix("Right")
		var turn: Quaternion = (_seen[b] as Quaternion) * (old[b] as Quaternion).inverse()
		if turn.w < 0.0:
			turn = -turn
		var spin := turn.get_axis() * minf(turn.get_angle() / maxf(dt, 0.001), 6.0) if turn.get_angle() > 0.0005 else Vector3.ZERO
		_links.append([b, float(RATE[kind]), _seen[b], spin, Vector3.ZERO, Quaternion.IDENTITY, Quaternion.IDENTITY, kind == "Hips"])
	_find_legs()
	for i in 2:
		_foot[i] = (_sk.global_transform * _sk.get_bone_global_pose(_legs[i][2])).orthonormalized()
	_start = [-1.0, -1.0]
	_seen.clear()

func _find_legs() -> void:
	if _legs.is_empty():
		for leg: Array in Hit.LEGS:
			_legs.append(leg.map(func(nm: String) -> int: return _sk.find_bone(EnemyRig.P + nm)))

func drop() -> void:
	live = false
	_links = []

## 1 = the gun still hangs in the hand of the ragdoll, 0 = held as the pose wants it.
func loose() -> float:
	return 1.0 - smoothstep(0.15, 1.0, age / slow) if live else 0.0

## A bullet while he gets up: the struck joint and the ones that carry it jerk and swing home. `turn` rad/s in the world.
func jerk(sk: Skeleton3D, bone: String, turn: Vector3) -> void:
	if not live:
		_sk = sk
		live = true
		stands = false
		slow = 1.0
		age = 9.0
		_shift = Vector3.ZERO
		_shift_v = Vector3.ZERO
		_put = Vector3.INF
		_links = []
		for b in sk.get_bone_count():
			var kind := String(sk.get_bone_name(b)).trim_prefix(EnemyRig.P).trim_prefix("Left").trim_prefix("Right")
			if RATE.has(kind) and not kind in ["Hips", "UpLeg", "Leg", "Foot", "ToeBase"]:
				_links.append([b, float(RATE[kind]), Quaternion.IDENTITY, Vector3.ZERO, Vector3.ZERO, Quaternion(0, 0, 0, 0), Quaternion.IDENTITY, false])
	for link: Array in _links:
		var p := _sk.get_bone_parent(link[0])
		var into := (_sk.global_basis.orthonormalized() * (_sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY)).inverse()
		if _sk.get_bone_name(link[0]) == EnemyRig.P + bone:
			link[3] += into * turn
		elif bone in ["Spine2", "Head", "LeftArm", "RightArm"] and _sk.get_bone_name(link[0]) in [EnemyRig.P + "Spine", EnemyRig.P + "Spine1"]:
			link[3] += into * turn * 0.4

## Call after everything else has written the pose of this frame.
func apply(dt: float, ahead: Vector3, rising := false) -> void:
	if not live:
		return
	var world := _sk.global_transform
	var goal: Array[Transform3D] = []
	if stands:
		for i in 2:
			goal.append((world * _sk.get_bone_global_pose(_legs[i][2])).orthonormalized())
	age += dt
	var most := 0.0
	for link: Array in _links:
		var b: int = link[0]
		var base := _sk.get_bone_pose_rotation(b)
		if not _fresh and base.is_equal_approx(link[5]):      # nobody has written this joint since: never add twice
			base = link[6]
		if _fresh:
			var was: Quaternion = link[2]
			if link[7]:
				var p := _sk.get_bone_parent(b)
				var into := (world * (_sk.get_bone_global_pose(p) if p >= 0 else Transform3D.IDENTITY)).affine_inverse()
				was = (into.basis.orthonormalized() * _hips.basis.orthonormalized()).get_rotation_quaternion()
				_shift = into * _hips.origin - _sk.get_bone_pose_position(b)
				_shift_v = into.basis * _hip_v
			var gap := was * base.inverse()
			if gap.w < 0.0:
				gap = -gap
			var size := gap.get_angle()
			link[4] = gap.get_axis() * size if size > 0.0005 else Vector3.ZERO
		elif dt > 0.0 and base.angle_to(link[6]) > SNAP * (0.6 if rising else 1.0) * dt + 0.04:
			# The animation itself jumps (another clip, a hand let go): the joint stays where it is drawn and swings over.
			var now: Vector3 = link[4]
			var drawn := Quaternion(now.normalized(), now.length()) * (link[6] as Quaternion) if now.length() > 0.0005 else (link[6] as Quaternion)
			var jump := drawn * base.inverse()
			if jump.w < 0.0:
				jump = -jump
			link[4] = jump.get_axis() * jump.get_angle() if jump.get_angle() > 0.0005 else Vector3.ZERO
		var rate: float = link[1] / slow
		var pull: Vector3 = (link[3] as Vector3) + (link[4] as Vector3) * rate
		var fade := exp(-rate * dt)
		link[4] = ((link[4] as Vector3) + pull * dt) * fade
		link[3] = ((link[3] as Vector3) - pull * rate * dt) * fade
		if link[7]:
			var pulled := _shift_v + _shift * rate
			_shift = (_shift + pulled * dt) * fade
			_shift_v = (_shift_v - pulled * rate * dt) * fade
			var at := _sk.get_bone_pose_position(b)
			_bare = _bare if at.is_equal_approx(_put) else at
			_sk.set_bone_pose_position(b, _bare + _shift)
			_put = _sk.get_bone_pose_position(b)
		var off: Vector3 = link[4]
		var much := off.length()
		most = maxf(most, much + (link[3] as Vector3).length() * 0.1)
		link[6] = base
		if much > 0.0005:
			base = Quaternion(off / much, much) * base
		_sk.set_bone_pose_rotation(b, base)
		link[5] = _sk.get_bone_pose_rotation(b)
	var feet_done := true
	if stands:
		feet_done = _step(goal, ahead)
	_fresh = false
	if most < 0.012 and _shift.length() * world.basis.get_scale().y < 0.005 and feet_done and not rising and age > KEEP:
		drop()

## Feet: each stays where it is until it is its turn. The one that is farther from its place goes first.
func _step(goal: Array[Transform3D], facing: Vector3) -> bool:
	if _start[0] < 0.0:
		var far := (_foot[0].origin - goal[0].origin).length() >= (_foot[1].origin - goal[1].origin).length()
		_start = [0.0 if far else NEXT, NEXT if far else 0.0]
	var into := _sk.global_transform.affine_inverse()
	var ahead := into.basis.orthonormalized() * facing
	var done := true
	for i in 2:
		var u := clampf((age - _start[i]) / STEP, 0.0, 1.0)
		done = done and u >= 1.0
		var k := smoothstep(0.0, 1.0, u)
		var gap := goal[i].origin - _foot[i].origin
		var at := _foot[i].origin + gap * k + Vector3.UP * minf(LIFT, gap.length() * 0.45) * sin(PI * u)
		var turn := _foot[i].basis.get_rotation_quaternion().slerp(goal[i].basis.get_rotation_quaternion(), k)
		var place := into * Transform3D(Basis(turn), at)
		Hit._plant(_sk, _legs[i], Transform3D(place.basis.orthonormalized(), place.origin), Vector3.ZERO, ahead * smoothstep(0.0, 0.45, age))      # the knee points where it was at first
	return done

