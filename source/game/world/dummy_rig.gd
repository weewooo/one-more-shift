class_name DummyRig
extends RefCounted
## Builds the 11-piece jointed ragdoll of a TargetDummy: pelvis, torso, head, upper/lower arms and legs. Parts are RagPart
## rigid bodies (layer 16, collide with world 1, standing dummies 8, other ragdolls 16) joined by cone-twist joints.
## Each part carries a Hitbox so shots still land while the body is physical.

const LAYER_RAG := 16
const MASK_RAG := 1 | 8 | 16
## name, parent, centre (standing pose, dummy space), size (radius, height; height 0 = sphere), zone, mass, colour key, joint anchor, joint span (rad)
const PARTS := [
	["pelvis", "", Vector3(0, 0.95, 0), Vector2(0.17, 0.36), 0, 9.0, "body", Vector3.ZERO, 0.0],
	["torso", "pelvis", Vector3(0, 1.3, 0), Vector2(0.2, 0.5), 0, 14.0, "body", Vector3(0, 1.1, 0), 0.6],
	["head", "torso", Vector3(0, 1.72, 0), Vector2(0.15, 0.0), 1, 4.0, "head", Vector3(0, 1.58, 0), 0.8],
	["arm_l_up", "torso", Vector3(-0.32, 1.38, 0), Vector2(0.06, 0.3), 0, 2.0, "limb", Vector3(-0.3, 1.5, 0), 1.4],
	["arm_l_lo", "arm_l_up", Vector3(-0.32, 1.1, 0), Vector2(0.055, 0.3), 0, 1.5, "limb", Vector3(-0.32, 1.25, 0), 1.2],
	["arm_r_up", "torso", Vector3(0.32, 1.38, 0), Vector2(0.06, 0.3), 0, 2.0, "limb", Vector3(0.3, 1.5, 0), 1.4],
	["arm_r_lo", "arm_r_up", Vector3(0.32, 1.1, 0), Vector2(0.055, 0.3), 0, 1.5, "limb", Vector3(0.32, 1.25, 0), 1.2],
	["leg_l_up", "pelvis", Vector3(-0.11, 0.7, 0), Vector2(0.08, 0.44), 0, 5.0, "limb", Vector3(-0.11, 0.92, 0), 1.0],
	["leg_l_lo", "leg_l_up", Vector3(-0.11, 0.24, 0), Vector2(0.07, 0.46), 0, 4.0, "limb", Vector3(-0.11, 0.47, 0), 1.2],
	["leg_r_up", "pelvis", Vector3(0.11, 0.7, 0), Vector2(0.08, 0.44), 0, 5.0, "limb", Vector3(0.11, 0.92, 0), 1.0],
	["leg_r_lo", "leg_r_up", Vector3(0.11, 0.24, 0), Vector2(0.07, 0.46), 0, 4.0, "limb", Vector3(0.11, 0.47, 0), 1.2],
]

## Builds parts + joints under `root` (a top_level Node3D at identity). `xf` is the dummy's global transform at build time.
static func build(root: Node3D, xf: Transform3D, owner_dummy: Node, lt: LocalTime, mats: Dictionary, damageable: Damageable) -> Array[RagPart]:
	var parts: Array[RagPart] = []
	var by_name := {}
	for spec in PARTS:
		var p := RagPart.new()
		p.name = spec[0]
		p.owner_dummy = owner_dummy
		p.lt = lt
		p.mass = spec[5]
		p.collision_layer = LAYER_RAG
		p.collision_mask = MASK_RAG
		p.freeze = true
		p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		p.can_sleep = false
		var r: float = spec[3].x
		var h: float = spec[3].y
		var shape: Shape3D
		var mesh: Mesh
		if h <= 0.0:
			var s := SphereShape3D.new()
			s.radius = r
			shape = s
			var sm := SphereMesh.new()
			sm.radius = r
			sm.height = r * 2.0
			mesh = sm
		else:
			var c := CapsuleShape3D.new()
			c.radius = r
			c.height = h
			shape = c
			var cm := CapsuleMesh.new()
			cm.radius = r
			cm.height = h
			mesh = cm
		var cs := CollisionShape3D.new()
		cs.shape = shape
		p.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mats[spec[6]]
		p.add_child(mi)
		p.meshes.append(mi)
		var hb := Hitbox.new()
		hb.zone = spec[4]
		hb.damageable = damageable
		var hcs := CollisionShape3D.new()
		hcs.shape = shape
		hb.add_child(hcs)
		hb.collision_layer = 0
		hb.add_to_group(AimAssist.GROUP)
		p.add_child(hb)
		p.hitbox = hb
		p.transform = xf * Transform3D(Basis.IDENTITY, spec[2])   # root is top_level at identity: set before entering the tree, or the body spawns at the origin (inside the player) and launches it
		root.add_child(p)
		parts.append(p)
		by_name[spec[0]] = p
	# joints + no self collision between any two parts
	for i in parts.size():
		for j in range(i + 1, parts.size()):
			parts[i].add_collision_exception_with(parts[j])
	for spec in PARTS:
		if spec[1] == "":
			continue
		var j := ConeTwistJoint3D.new()
		j.name = "J_" + spec[0]
		# joint x axis = limb axis (twist), anchor at the pose joint position
		j.transform = xf * Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), spec[7])
		root.add_child(j)
		j.node_a = j.get_path_to(by_name[spec[1]])
		j.node_b = j.get_path_to(by_name[spec[0]])
		j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, float(spec[8]))
		j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, 0.5)
		j.set_param(ConeTwistJoint3D.PARAM_BIAS, 0.3)
		j.set_param(ConeTwistJoint3D.PARAM_RELAXATION, 1.0)
	return parts

## Standing pose (dummy space) of a part.
static func stand_pose(i: int) -> Vector3:
	return PARTS[i][2]
