class_name HandRig
extends Node3D
## One glove with its forearm sleeve (meshes: blender/oms_hands). Origin = middle of the palm, -z = where the fingers point,
## y = towards the index finger, the palm looks to -x on the right hand and to +x on the left one.
## A pose is 21 angles: index, middle, ring, little x (spread, bend, bend, bend), thumb x (spread, bend, bend, bend, roll).

const POSE_SIZE := 21
const DIGITS: Array[StringName] = [&"index", &"middle", &"ring", &"little", &"thumb"]
const MESHES := {1: [preload("res://assets/models/oms_hands/glove_r.res"), preload("res://assets/models/oms_hands/sleeve_r.res")],
	-1: [preload("res://assets/models/oms_hands/glove_l.res"), preload("res://assets/models/oms_hands/sleeve_l.res")]}
## Furthest the forearm may leave the line of the hand (rad): down, up, towards the back, towards the palm.
const WRIST := [deg_to_rad(48.0), deg_to_rad(30.0), deg_to_rad(60.0), deg_to_rad(35.0)]
const BALL := 17              ## helper joint in the ball of the thumb: turns half as far as the root of the thumb, no angles of its own
const FOREARM := 1

var side := 1
var skeleton := Skeleton3D.new()
var glove := MeshInstance3D.new()
var sleeve := MeshInstance3D.new()
var angles := PackedFloat32Array()    ## of the last pose, only fingers() changes them
var wrist_bend := Vector2.ZERO        ## how far the elbow asked for more than the wrist allows (rad), for tests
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

## Turns the forearm towards the elbow (parent space), but never further than a wrist bends.
func forearm(elbow: Vector3) -> void:
	var to := (transform.affine_inverse() * elbow - _rest[FOREARM].origin).normalized()
	var up := atan2(to.y, to.z)
	var out := atan2(to.x * side, to.z)
	var up_ok := clampf(up, -WRIST[0], WRIST[1])
	var out_ok := clampf(out, -WRIST[3], WRIST[2])
	wrist_bend = Vector2(up_ok, out_ok)
	var z := Vector3(tan(out_ok) * side, tan(up_ok), 1.0).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var turn := Basis(x, z.cross(x), z)
	skeleton.set_bone_pose_rotation(FOREARM, turn.get_rotation_quaternion())
	sleeve.transform = Transform3D(turn, _rest[FOREARM].origin)

## Middle of the pad of a finger (0 index .. 4 thumb) in the space of the hand.
func pad(digit: int) -> Vector3:
	var tip := skeleton.get_bone_global_pose(4 + digit * 3)
	var name_ := String(DIGITS[digit])
	var length: float = glove.mesh.get_meta(&"lengths")[name_][2]
	var radius: float = glove.mesh.get_meta(&"radii")[name_][3]
	return tip * Vector3(-side * radius * 0.95, 0.0, -length * 0.58)
