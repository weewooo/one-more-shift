class_name InfectedMoves
extends Resource
## Every zombie move, written by blender/oms_zombie_anim/export.py. 16-bit turns against the parent bone, measured in the T-pose in
## actor axes, so both skeletons and mirrored playback use the same data. Clips are unpacked on first use, once per skeleton type.

const PATH := "res://assets/animations/infected/moves.tres"
const FPS := 30.0
const COUNT := 22
const ROW := 4 + COUNT * 4
const BONES: PackedStringArray = ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
	"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
const MIRROR: PackedInt32Array = [0, 1, 2, 3, 4, 5, 10, 11, 12, 13, 6, 7, 8, 9, 18, 19, 20, 21, 14, 15, 16, 17]

## One unpacked move: local bone rotations, frame after frame, ready for Skeleton3D.
class Clip extends RefCounted:
	var frames := 0
	var length := 0.0
	var speed := 0.0    ## m/s the feet were keyed for
	var impact := 0.0   ## s, moment a strike connects
	var loop := false
	var rot: Array[Quaternion] = []
	var hip := PackedVector3Array()
	var feet := PackedByteArray()   ## bit 1 = left foot planted, bit 2 = right

## Rest pose of one skeleton type and the clips unpacked for it.
class Rig extends RefCounted:
	var bone := PackedInt32Array()
	var pre: Array[Quaternion] = []
	var post: Array[Quaternion] = []
	var hip := Vector3.ZERO
	var size := 1.0
	var clips := {}

@export var names := PackedStringArray()
@export var info := PackedFloat32Array()   ## per move: first frame, frames, speed, impact, loop
@export var frames := PackedByteArray()

static var _shared: InfectedMoves
static var _rigs := {}

static func shared() -> InfectedMoves:
	if _shared == null:
		_shared = load(PATH) as InfectedMoves if ResourceLoader.exists(PATH) else null
		if _shared == null:
			_shared = InfectedMoves.new()
	return _shared

func length_of(move: StringName) -> float:
	var i := names.find(move)
	if i < 0:
		return 0.0
	return (info[i * 5 + 1] - (0.0 if info[i * 5 + 4] > 0.0 else 1.0)) / FPS

## m/s a gait was recorded at, for a body of normal height.
func speed_of(move: StringName) -> float:
	var i := names.find(move)
	return maxf(info[i * 5 + 2], 0.1) if i >= 0 else 1.0

static func rig_of(sk: Skeleton3D) -> Rig:
	var key := []
	for nm in BONES:
		key.append(sk.get_bone_global_rest(sk.find_bone(EnemyRig.P + nm)))
	var id := key.hash()
	if _rigs.has(id):
		return _rigs[id]
	var rig := Rig.new()
	for i in COUNT:
		var bone := sk.find_bone(EnemyRig.P + BONES[i])
		var parent := sk.get_bone_parent(bone)
		rig.bone.append(bone)
		rig.post.append((key[i] as Transform3D).basis.get_rotation_quaternion())
		rig.pre.append(sk.get_bone_global_rest(parent).basis.get_rotation_quaternion().inverse() if parent >= 0 else Quaternion.IDENTITY)
	rig.hip = (key[0] as Transform3D).origin
	rig.size = rig.hip.y / 0.939
	_rigs[id] = rig
	return rig

func clip(rig: Rig, move: StringName, mirrored := false) -> Clip:
	var id := StringName(move + "~") if mirrored else move
	var known: Clip = rig.clips.get(id)
	if known != null:
		return known
	var i := names.find(move)
	if i < 0:
		# Never the bind pose: an unknown move becomes the plainest walk or idle.
		push_warning("unknown zombie move " + move)
		var text := String(move)
		var spare := &"shamble_drunk" if text.contains("shamble") or text.contains("walk") or text.contains("jog") or text.contains("sprint") or text.contains("run") else &"idle_sway"
		var stand_in := clip(rig, spare, mirrored) if names.has(spare) else _hanging(rig)
		rig.clips[id] = stand_in
		return stand_in
	var c := Clip.new()
	var first := int(info[i * 5])
	c.frames = int(info[i * 5 + 1])
	c.speed = info[i * 5 + 2] * rig.size
	c.impact = info[i * 5 + 3]
	c.loop = info[i * 5 + 4] > 0.0
	c.length = length_of(move)
	c.rot.resize(c.frames * COUNT)
	c.hip.resize(c.frames)
	c.feet.resize(c.frames)
	var side := -1.0 if mirrored else 1.0
	for f in c.frames:
		var at := (first + f) * ROW * 2
		c.hip[f] = rig.hip + Vector3(frames.decode_s16(at) * side, frames.decode_s16(at + 2), frames.decode_s16(at + 4)) * (rig.size / 8000.0)
		var feet := frames.decode_s16(at + 6)
		c.feet[f] = feet if not mirrored else ((feet & 1) << 1 | feet >> 1)
		for b in COUNT:
			var from := at + 8 + (MIRROR[b] if mirrored else b) * 8
			var q := Quaternion(frames.decode_s16(from), frames.decode_s16(from + 2) * side, frames.decode_s16(from + 4) * side, frames.decode_s16(from + 6))
			c.rot[f * COUNT + b] = (rig.pre[b] * q.normalized() * rig.post[b]).normalized()
	rig.clips[id] = c
	return c

## Last resort when the data file is missing: standing with the arms down.
static func _hanging(rig: Rig) -> Clip:
	push_error("zombie moves are missing: " + PATH)
	var c := Clip.new()
	c.frames = 1
	c.length = 1.0
	c.speed = 1.0
	c.loop = true
	c.hip = PackedVector3Array([rig.hip])
	c.feet = PackedByteArray([3])
	for b in COUNT:
		var turn := Quaternion.IDENTITY
		if b == 7 or b == 11:
			turn = Quaternion(Vector3.BACK, 1.35 if b == 7 else -1.35)
		elif b == 1 or b == 3:
			turn = Quaternion(Vector3.RIGHT, -0.18)
		c.rot.append((rig.pre[b] * turn * rig.post[b]).normalized())
	return c

## Lays one frame of a move over the current pose of any skeleton with the Mixamo names, for bodies that are not driven by InfectedAnim
## (wounded people). `t` in seconds, `from` and `to` are places in BONES: 0..22 whole body, 1..14 trunk and arms. The hips only
## follow when `from` is 0.
static func lay(sk: Skeleton3D, move: StringName, t: float, mirrored := false, weight := 1.0, from := 0, to := COUNT) -> void:
	var rig := rig_of(sk)
	var c := shared().clip(rig, move, mirrored)
	var at := fposmod(t * FPS, float(c.frames)) if c.loop else clampf(t * FPS, 0.0, c.frames - 1.0)
	var i := mini(int(at), c.frames - 1)
	var j := (i + 1) % c.frames if c.loop else mini(i + 1, c.frames - 1)
	var k := at - i
	if from == 0:
		sk.set_bone_pose_position(rig.bone[0], sk.get_bone_pose_position(rig.bone[0]).lerp(c.hip[i].lerp(c.hip[j], k), weight))
	for b in range(from, to):
		var q := c.rot[i * COUNT + b].slerp(c.rot[j * COUNT + b], k)
		sk.set_bone_pose_rotation(rig.bone[b], q if weight >= 1.0 else sk.get_bone_pose_rotation(rig.bone[b]).slerp(q, weight))
