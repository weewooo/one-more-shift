class_name HandRig
extends Node3D
## One glove with its forearm sleeve (meshes: blender/oms_hands). Origin = middle of the palm, -z = where the fingers point,
## y = towards the index finger, the palm looks to -x on the right hand and to +x on the left one.
## A pose is 21 angles: index, middle, ring, little x (spread, bend, bend, bend), thumb x (spread, bend, bend, bend, roll).

const POSE_SIZE := 21
const DIGITS: Array[StringName] = [&"index", &"middle", &"ring", &"little", &"thumb"]
const MESHES := {1: [preload("res://assets/models/oms_hands/glove_r.res"), preload("res://assets/models/oms_hands/sleeve_r.res")],
	-1: [preload("res://assets/models/oms_hands/glove_l.res"), preload("res://assets/models/oms_hands/sleeve_l.res")]}
## Furthest the forearm may leave the line of the hand (rad), whatever way. A fist round a grip bends no further, beyond this it looks broken.
const WRIST := deg_to_rad(28.0)
const WRIST_WORK := deg_to_rad(42.0)   ## a hand at the bolt or over the action: only as far as it takes to bring the elbow down again
## blender/oms_hands/design.py: the hem starts 22 mm behind the wrist and the strap ends at 9 mm.
## Seat the hem 3 mm over the strap at the baked mesh scale, leaving the front of the strap visible.
const CUFF_ADVANCE := (22.0 - 9.0 + 3.0) * 0.00093
const BALL := 17              ## helper joint in the ball of the thumb: turns half as far as the root of the thumb, no angles of its own
const FOREARM := 1

var side := 1
var skeleton := Skeleton3D.new()
var glove := MeshInstance3D.new()
var sleeve := MeshInstance3D.new()
var angles := PackedFloat32Array()    ## of the last pose, only fingers() changes them
var straight := false                 ## a single firing hand stays aligned with its sleeve
var wrist_bend := 0.0                 ## angle between hand and forearm in this picture (rad), for tests
var _rest: Array[Transform3D] = []

## `mats` = surface name -> material (back, grip, trim, cloth, hem).
func _init(which := 1, mats := {}) -> void:
	side = which
	name = "RightGlove" if side == 1 else "LeftGlove"
	var bones: Array = MESHES[side][0].get_meta(&"bones")
	var skin := Skin.new()
	for i in bones.size():
		skeleton.add_bone(bones[i][0])
		_rest.append(bones[i][2])
		if bones[i][1] >= 0:
			skeleton.set_bone_parent(i, bones[i][1])
			_rest[i] = (bones[bones[i][1]][2] as Transform3D).affine_inverse() * bones[i][2]
		skeleton.set_bone_rest(i, _rest[i])
		skeleton.set_bone_pose(i, _rest[i])
		skin.add_bind(i, (bones[i][2] as Transform3D).affine_inverse())
	add_child(skeleton)
	glove.mesh = MESHES[side][0]
	skeleton.add_child(glove)
	glove.skin = skin
	glove.skeleton = NodePath("..")
	sleeve.mesh = MESHES[side][1]
	add_child(sleeve)
	for piece in [glove, sleeve] as Array[MeshInstance3D]:
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.extra_cull_margin = 4.0
		piece.layers = ViewMaterials.LAYER
		for i in piece.mesh.get_surface_count():
			piece.set_surface_override_material(i, mats.get(piece.mesh.surface_get_name(i)))
	var flat := PackedFloat32Array()
	flat.resize(POSE_SIZE)
	fingers(flat)

## A hand that holds still costs nothing.
func fingers(pose: PackedFloat32Array) -> void:
	if pose == angles:
		return
	angles = pose.duplicate()
	for d in 5:
		for k in 3:
			var turn := Quaternion(Vector3.UP, side * pose[d * 4 + 1 + k])
			if k == 0:
				turn = Quaternion(Vector3.RIGHT, pose[d * 4]) * turn
				if d == 4:
					turn *= Quaternion(Vector3.BACK, side * pose[20])
			var bone := 2 + d * 3 + k
			skeleton.set_bone_pose_rotation(bone, _rest[bone].basis.get_rotation_quaternion() * turn)
			if d == 4 and k == 0 and _rest.size() > BALL:
				skeleton.set_bone_pose_rotation(BALL, _rest[BALL].basis.get_rotation_quaternion() * Quaternion.IDENTITY.slerp(turn, 0.5))

## Turns the forearm towards the elbow (parent space). Where the wrist ends the elbow gives way, never the wrist: it lies out of the
## picture, a broken wrist does not. The shortest turn, so the sleeve never twists.
## `down` = towards the floor of the picture (parent space). `hang` = how steeply (sine) a working arm should drop, 0 = the hand holds.
func forearm(elbow: Vector3, down := Vector3.DOWN, hang := 0.0) -> void:
	if straight:
		# The entire hand follows the gun. Do not bend the cuff towards the off-screen elbow.
		wrist_bend = 0.0
		skeleton.set_bone_pose_rotation(FOREARM, Quaternion.IDENTITY)
		sleeve.transform = Transform3D(Basis.IDENTITY, _rest[FOREARM].origin + Vector3.FORWARD * CUFF_ADVANCE)
		return
	var to := (transform.affine_inverse() * elbow - _rest[FOREARM].origin).normalized()
	var angle := Vector3.BACK.angle_to(to)
	wrist_bend = minf(angle, WRIST)
	var turn := Quaternion.IDENTITY
	var axis := Vector3.BACK.cross(to)
	if axis.length_squared() > 1e-8:
		axis = axis.normalized()
		if hang > 0.0:
			var drop := (transform.basis * (Quaternion(axis, wrist_bend) * Vector3.BACK)).dot(down)
			wrist_bend = minf(angle, lerpf(WRIST, WRIST_WORK, clampf((hang - drop) / 0.3, 0.0, 1.0)))
		turn = Quaternion(axis, wrist_bend)
	skeleton.set_bone_pose_rotation(FOREARM, turn)
	sleeve.transform = Transform3D(Basis(turn), _rest[FOREARM].origin)

## Middle of the pad of a finger (0 index .. 4 thumb) in the space of the hand.
func pad(digit: int) -> Vector3:
	var tip := skeleton.get_bone_global_pose(4 + digit * 3)
	var name_ := String(DIGITS[digit])
	var length: float = glove.mesh.get_meta(&"lengths")[name_][2]
	var radius: float = glove.mesh.get_meta(&"radii")[name_][3]
	return tip * Vector3(-side * radius * 0.95, 0.0, -length * 0.58)
