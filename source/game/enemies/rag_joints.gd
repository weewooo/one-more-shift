extends RefCounted
## Joints of a ragdoll, built the moment it starts and freed when it stops: human ranges instead of one cone for everything (knees and
## elbows only bend one way), pivots taken from the pose of that moment so that nothing is pulled together, and a friction in every
## joint that can only brake. Muscles that let go are nothing else than this friction fading out, so it can never make a body dance.

const LATERAL := 0        ## main axis across the body
const VERTICAL := 1       ## main axis upwards
## bone: [parent, main axis, range about it, range about the 2nd, range about the 3rd axis (deg), share of the friction]
## Turns are right-handed about right, up and back in the bind pose. VERTICAL orders them up, back, right.
const PARTS := {
	"Spine": ["Hips", LATERAL, [-40, 18], [-20, 20], [-20, 20], 1.0],
	"Spine2": ["Spine", LATERAL, [-35, 15], [-25, 25], [-18, 18], 1.0],
	"Neck": ["Spine2", LATERAL, [-35, 28], [-35, 35], [-25, 25], 0.22],
	"Head": ["Neck", LATERAL, [-30, 25], [-38, 38], [-20, 20], 0.16],
	"LeftArm": ["Spine2", LATERAL, [-60, 60], [-125, 40], [-70, 95], 0.30],
	"RightArm": ["Spine2", LATERAL, [-60, 60], [-40, 125], [-95, 70], 0.30],
	"LeftForeArm": ["LeftArm", VERTICAL, [-140, 3], [-8, 8], [-50, 50], 0.16],
	"RightForeArm": ["RightArm", VERTICAL, [-3, 140], [-8, 8], [-50, 50], 0.16],
	"LeftUpLeg": ["Hips", LATERAL, [-36, 100], [-35, 35], [-45, 14], 1.0],
	"RightUpLeg": ["Hips", LATERAL, [-36, 100], [-35, 35], [-14, 45], 1.0],
	"LeftLeg": ["LeftUpLeg", LATERAL, [-140, 2], [-8, 8], [-5, 5], 0.8],
	"RightLeg": ["RightUpLeg", LATERAL, [-140, 2], [-8, 8], [-5, 5], 0.8],
	"LeftFoot": ["LeftLeg", LATERAL, [-40, 30], [-12, 12], [-12, 12], 0.25],
	"RightFoot": ["RightLeg", LATERAL, [-40, 30], [-12, 12], [-12, 12], 0.25],
}

## A dead man's back: how far trunk and hips may go backwards (deg). Together the ranges above fold a body in half at the belt.
const BACK := {"Spine": 7.0, "Spine2": 6.0, "LeftUpLeg": -14.0, "RightUpLeg": -14.0}

var rids := {}            ## bone -> joint
var _frames := {}         ## bone -> [axes in the parent, axes in the bone]
var _torque := {}

func build(sk: Skeleton3D, by_name: Dictionary) -> void:
	free_all()
	var right := (_rest(sk, "RightUpLeg").origin - _rest(sk, "LeftUpLeg").origin).normalized()
	var up := (_rest(sk, "Spine2").origin - _rest(sk, "Hips").origin).slide(right).normalized()
	var frame := Basis(right, up, right.cross(up))
	var upright := Basis(up, right.cross(up), right)
	for bone: String in PARTS:
		var spec: Array = PARTS[bone]
		var a := by_name.get(spec[0]) as PhysicalBone3D
		var b := by_name.get(bone) as PhysicalBone3D
		if a == null or b == null:
			continue
		var axes := frame if spec[1] == LATERAL else upright
		var in_a := _rest(sk, spec[0]).basis.orthonormalized().inverse() * axes
		var in_b := _rest(sk, bone).basis.orthonormalized().inverse() * axes
		var pivot := a.global_transform.affine_inverse() * b.global_position
		var rid := PhysicsServer3D.joint_create()
		PhysicsServer3D.joint_make_generic_6dof(rid, a.get_rid(), Transform3D(in_a, pivot), b.get_rid(), Transform3D(in_b, Vector3.ZERO))
		# A pose outside the human range (a keyed one can be) widens its own joint. It is never forced back with a jerk.
		_frames[bone] = [in_a, in_b]
		var now := _now(a, b, bone)
		for k in 3:
			var least := minf(deg_to_rad(spec[2 + k][0]), now[k] - 0.02)
			var most := maxf(deg_to_rad(spec[2 + k][1]), now[k] + 0.02)
			# The engine counts the other way round.
			_param(rid, k, PhysicsServer3D.G6DOF_JOINT_ANGULAR_LOWER_LIMIT, maxf(-most, -3.1))
			_param(rid, k, PhysicsServer3D.G6DOF_JOINT_ANGULAR_UPPER_LIMIT, minf(-least, 3.1))
			PhysicsServer3D.generic_6dof_joint_set_flag(rid, k, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_ANGULAR_LIMIT, true)
			# Without these the pivot is free and the body falls apart.
			_param(rid, k, PhysicsServer3D.G6DOF_JOINT_LINEAR_LOWER_LIMIT, 0.0)
			_param(rid, k, PhysicsServer3D.G6DOF_JOINT_LINEAR_UPPER_LIMIT, 0.0)
			PhysicsServer3D.generic_6dof_joint_set_flag(rid, k, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_LINEAR_LIMIT, true)
			PhysicsServer3D.generic_6dof_joint_set_flag(rid, k, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_MOTOR, true)
			_param(rid, k, PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_TARGET_VELOCITY, 0.0)
			_param(rid, k, PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_FORCE_LIMIT, 0.0)
		rids[bone] = rid

## The narrow back from here on. A pose that is already further stays where it is, it only cannot go on.
func stiffen_back(by_name: Dictionary) -> void:
	for bone: String in BACK:
		if not rids.has(bone):
			continue
		var x := _now(by_name[PARTS[bone][0]], by_name[bone], bone).x
		var back := deg_to_rad(BACK[bone])
		if bone.ends_with("Leg"):
			_param(rids[bone], 0, PhysicsServer3D.G6DOF_JOINT_ANGULAR_UPPER_LIMIT, -minf(back, x - 0.02))
		else:
			_param(rids[bone], 0, PhysicsServer3D.G6DOF_JOINT_ANGULAR_LOWER_LIMIT, -maxf(back, x + 0.02))

func _now(a: PhysicalBone3D, b: PhysicalBone3D, bone: String) -> Vector3:
	var turn: Basis = (a.global_basis.orthonormalized() * _frames[bone][0]).inverse() * (b.global_basis.orthonormalized() * _frames[bone][1])
	return _angles(turn.get_rotation_quaternion())

## Friction in Nm: trunk, left leg, right leg. `arms` < 0 = like the trunk.
func hold(trunk: float, left: float, right: float, arms := -1.0) -> void:
	for bone: String in rids:
		var leg := bone.ends_with("Leg") or bone.ends_with("Foot")
		var arm := bone.ends_with("Arm") and arms >= 0.0
		var t := (arms if arm else trunk if not leg else (left if bone.begins_with("Left") else right)) * float(PARTS[bone][5])
		if absf(t - float(_torque.get(bone, -1.0))) < 0.02 * maxf(t, 0.05):
			continue
		_torque[bone] = t
		for k in 3:
			_param(rids[bone], k, PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_FORCE_LIMIT, t)

func free_all() -> void:
	for bone: String in rids:
		PhysicsServer3D.free_rid(rids[bone])
	rids.clear()
	_frames.clear()
	_torque.clear()

static func _param(rid: RID, axis: int, what: PhysicsServer3D.G6DOFJointAxisParam, value: float) -> void:
	PhysicsServer3D.generic_6dof_joint_set_param(rid, axis as Vector3.Axis, what, value)

static func _rest(sk: Skeleton3D, bone: String) -> Transform3D:
	return sk.get_bone_global_rest(sk.find_bone(EnemyRig.P + bone))

## Twist about x first, then the swing, as the solver splits it.
static func _angles(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var twist := Quaternion(q.x, 0.0, 0.0, q.w)
	twist = twist.normalized() if twist.length_squared() > 1e-8 else Quaternion.IDENTITY
	var swing := q * twist.inverse()
	return Vector3(2.0 * atan2(twist.x, twist.w), 2.0 * atan2(swing.y, swing.w), 2.0 * atan2(swing.z, swing.w))
