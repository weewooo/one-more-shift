extends RefCounted
## Measures the DRAWN body of one enemy, once per rendered frame: how fast its joints turn, how fast it travels, how much a standing foot slides.
## Used by qa_pose_watch.gd ("never frozen") and qa_zombie_move.gd. A trembling of a thousandth of a degree is not motion: the old
## comparison "the pose is not exactly the same" took it for one and therefore called a body in a hit stop or a stiff stagger alive.
const BONES := ["Hips", "Spine", "Spine2", "Head", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg"]
const STILL_TURN := 0.45          ## rad/s, mean of all joints. A calm idle turns with about 0.6, a slow shamble with 1.5
const STILL_MOVE := 0.25          ## m/s, middle of the body

var turn := 0.0                   ## rad/s, mean of all joints
var move := 0.0                   ## m/s
var still := 0.0                  ## s without a break
var longest := 0.0
var hips := Vector3.ZERO
var tilt := 0.0                   ## rad, trunk against upright
var _was: Array[Quaternion] = []

## Turns and places as they are on the screen: the physical bones while they own the body, else the skeleton.
static func bone_of(e: Rifleman, nm: String) -> Transform3D:
	var pb: PhysicalBone3D = e.physical.by_name.get(nm) if e.physical.simulating else null
	if pb != null:
		return pb.global_transform
	return e.skeleton.global_transform * e.skeleton.get_bone_global_pose(e.skeleton.find_bone(EnemyRig.P + nm))

func look(e: Rifleman, dt: float) -> void:
	var now: Array[Quaternion] = []
	for nm: String in BONES:
		now.append(bone_of(e, nm).basis.orthonormalized().get_rotation_quaternion())
	var at := bone_of(e, "Hips").origin
	tilt = (bone_of(e, "Spine2").origin - at).angle_to(Vector3.UP)
	if not _was.is_empty() and dt > 0.0:
		turn = 0.0
		for i in now.size():
			turn += now[i].angle_to(_was[i]) / dt / now.size()
		move = at.distance_to(hips) / dt
	still = still + dt if not _was.is_empty() and turn < STILL_TURN and move < STILL_MOVE else 0.0
	longest = maxf(longest, still)
	_was = now
	hips = at

func forget() -> void:
	_was = []
	still = 0.0
