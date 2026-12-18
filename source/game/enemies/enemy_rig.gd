class_name EnemyRig
extends RefCounted
## Body parts of a Mixamo-skeleton enemy: one table drives both the weapon hitboxes (Area3D on layer 2 under BoneAttachment3D,
## so shots land on the animated or ragdolled body) and the PhysicalBoneSimulator3D ragdoll (cone-twist joints with limits).

const P := "mixamorig_"
const LAYER_RAG := 16
const MASK_RAG := 1
enum Shape { CAPSULE, SPHERE, HIPS }
## bone, child (length to it), radius, shape, mass, zone (0 BODY, 1 HEAD), swing deg, twist deg, hitbox radius bonus
const PARTS := [
	["Hips", "Spine", 0.12, Shape.HIPS, 10.0, 0, 0.0, 0.0, 0.03],
	["Spine", "Spine2", 0.15, Shape.CAPSULE, 8.0, 0, 30.0, 20.0, 0.03],
	["Spine2", "Neck", 0.17, Shape.CAPSULE, 9.0, 0, 30.0, 20.0, 0.03],
	["Neck", "Head", 0.06, Shape.CAPSULE, 1.5, 0, 35.0, 30.0, 0.0],
	["Head", "HeadTop_End", 0.115, Shape.SPHERE, 4.5, 1, 40.0, 35.0, 0.02],
	["LeftArm", "LeftForeArm", 0.055, Shape.CAPSULE, 2.0, 0, 75.0, 40.0, 0.02],
	["LeftForeArm", "LeftHand", 0.05, Shape.CAPSULE, 1.5, 0, 55.0, 30.0, 0.02],
	["RightArm", "RightForeArm", 0.055, Shape.CAPSULE, 2.0, 0, 75.0, 40.0, 0.02],
	["RightForeArm", "RightHand", 0.05, Shape.CAPSULE, 1.5, 0, 55.0, 30.0, 0.02],
	["LeftUpLeg", "LeftLeg", 0.085, Shape.CAPSULE, 6.0, 0, 50.0, 25.0, 0.02],
	["LeftLeg", "LeftFoot", 0.065, Shape.CAPSULE, 4.0, 0, 55.0, 20.0, 0.02],
	["LeftFoot", "LeftToeBase", 0.045, Shape.CAPSULE, 1.2, 0, 30.0, 15.0, 0.0],
	["RightUpLeg", "RightLeg", 0.085, Shape.CAPSULE, 6.0, 0, 50.0, 25.0, 0.02],
	["RightLeg", "RightFoot", 0.065, Shape.CAPSULE, 4.0, 0, 55.0, 20.0, 0.02],
	["RightFoot", "RightToeBase", 0.045, Shape.CAPSULE, 1.2, 0, 30.0, 15.0, 0.0],
]
const HITBOX_SKIP := ["Neck", "LeftFoot", "RightFoot"]

## Length from a bone to its listed child along the rest pose.
static func length_of(sk: Skeleton3D, bone: String, child: String) -> float:
	var a := sk.find_bone(P + bone)
	var b := sk.find_bone(P + child)
	if a < 0 or b < 0:
		return 0.2
	return (sk.get_bone_global_rest(b).origin - sk.get_bone_global_rest(a).origin).length()

## Shape + its transform in the bone frame (bone Y points to the child).
static func shape_for(sk: Skeleton3D, part: Array, extra := 0.0) -> Array:
	var r: float = part[2] + extra
	var len := length_of(sk, part[0], part[1])
	match int(part[3]):
		Shape.SPHERE:
			var s := SphereShape3D.new()
			s.radius = r
			return [s, Transform3D(Basis.IDENTITY, Vector3(0, len * 0.5, 0.03))]
		Shape.HIPS:
			var c := CapsuleShape3D.new()
			c.radius = r
			c.height = 0.34 + extra * 2.0
			return [c, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0, 0.02, 0))]
		_:
			var c2 := CapsuleShape3D.new()
			c2.radius = r
			c2.height = maxf(len + r, r * 2.01)
			return [c2, Transform3D(Basis.IDENTITY, Vector3(0, len * 0.5, 0))]

## Hit zones: BoneAttachment3D per part with a Hitbox (layer 2, group aim_target) bound to `damageable`.
static func build_hitboxes(sk: Skeleton3D, damageable: Damageable) -> Array[Hitbox]:
	var out: Array[Hitbox] = []
	for part in PARTS:
		if HITBOX_SKIP.has(part[0]):
			continue
		var att := BoneAttachment3D.new()
		att.name = "Hit" + String(part[0])
		att.bone_name = P + part[0]
		sk.add_child(att)
		var hb := Hitbox.new()
		hb.zone = WeaponDef.Zone.HEAD if int(part[5]) == 1 else WeaponDef.Zone.BODY
		hb.damageable = damageable
		hb.name = "Hitbox"
		var sh := shape_for(sk, part, float(part[8]))
		var cs := CollisionShape3D.new()
		cs.shape = sh[0]
		cs.transform = sh[1]
		hb.add_child(cs)
		att.add_child(hb)
		hb.add_to_group(&"aim_target")
		out.append(hb)
	return out

## PhysicalBoneSimulator3D with one PhysicalBone3D per part. Not simulating until physical_bones_start_simulation().
static func build_ragdoll(sk: Skeleton3D, node_owner: Node) -> PhysicalBoneSimulator3D:
	var sim := PhysicalBoneSimulator3D.new()
	sim.name = "Ragdoll"
	sk.add_child(sim)
	for part in PARTS:
		var pb := PhysicalBone3D.new()
		pb.name = "PB_" + String(part[0])
		pb.bone_name = P + part[0]
		pb.mass = part[4]
		pb.friction = 0.9
		pb.bounce = 0.0
		pb.collision_layer = LAYER_RAG
		pb.collision_mask = MASK_RAG
		var sh := shape_for(sk, part)
		var cs := CollisionShape3D.new()
		cs.shape = sh[0]
		cs.transform = sh[1]
		pb.add_child(cs)
		if String(part[0]) != "Hips":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.joint_offset = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO)
			pb.set("joint_constraints/swing_span", float(part[6]))
			pb.set("joint_constraints/twist_span", float(part[7]))
			pb.set("joint_constraints/bias", 0.3)
			pb.set("joint_constraints/softness", 0.8)
			pb.set("joint_constraints/relaxation", 1.0)
		sim.add_child(pb)
	return sim

static func bones_of(sim: PhysicalBoneSimulator3D) -> Array[PhysicalBone3D]:
	var out: Array[PhysicalBone3D] = []
	for c in sim.get_children():
		if c is PhysicalBone3D:
			out.append(c)
	return out
