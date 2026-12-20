extends RefCounted
## One planted boot. The same geometry is reused by KickLeg for every pose.
## Positive local Z runs up the leg, local Y points along the toe.
const SOLE := 0.277
const ANKLE := Vector3(0, 0, -0.12)
const KNEE := Vector3(0, 0, 0.30)
const LENGTH := 0.42

var grounded := false
var previous := Transform3D.IDENTITY
var current := Transform3D.IDENTITY
var ready := false
var _rig: Skeleton3D
var _materials: Array[ShaderMaterial] = []

func collect(root: Node3D, other: Node3D) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if other != null and other.is_ancestor_of(node):
			continue
		var mat := (node as MeshInstance3D).material_override as ShaderMaterial
		if mat and mat not in _materials:
			_materials.append(mat)

## Add weights to the existing trouser loft and its two knee folds. The shoe
## and laces remain rigid at the contact, independently of shin rotation.
func bind(root: Node3D, other: Node3D) -> void:
	_rig = Skeleton3D.new()
	root.add_child(_rig)
	var skin := Skin.new()
	for bone in ["Shin", "Thigh"]:
		_rig.add_bone(bone)
		skin.add_bind(_rig.get_bone_count() - 1, Transform3D.IDENTITY)
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if other != null and other.is_ancestor_of(node):
			continue
		var part := node as MeshInstance3D
		if part.get_parent() != root or part.get_aabb().end.z < 0.26:
			continue
		var arrays := part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		var weights := PackedFloat32Array()
		for p in points:
			var bend := smoothstep(KNEE.z - 0.085, KNEE.z + 0.085, p.z)
			indices.append_array(PackedInt32Array([0, 1, 0, 0]))
			weights.append_array(PackedFloat32Array([1.0 - bend, bend, 0.0, 0.0]))
		arrays[Mesh.ARRAY_BONES] = indices
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		var cloth := ArrayMesh.new()
		cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		part.mesh = cloth
		part.skin = skin
		part.skeleton = part.get_path_to(_rig)

func projection(action: float, fov: float) -> void:
	for mat in _materials:
		# Normal world depth stops a boot from appearing through stairs.
		mat.set_shader_parameter(&"preview", action <= 0.0)
		mat.set_shader_parameter(&"vm_fov", fov)
		mat.set_shader_parameter(&"depth_squash", 0.92 * action)

func reset() -> void:
	if ready and _rig:
		_rig.reset_bone_poses()
	grounded = false
	ready = false

## Contact length is limited by leg reach, including at sprint speed.
static func stride(phase: float, plant: float) -> Vector2:
	if phase < plant:
		return Vector2(1.0 - 2.0 * phase / plant, 0.0)
	var swing := (phase - plant) / (2.0 - plant)
	return Vector2(2.0 * smoothstep(0.0, 1.0, swing) - 1.0, sin(PI * swing))

static func frame(forward: Vector3, normal: Vector3) -> Basis:
	var toe := forward.slide(normal).normalized()
	return Basis(toe.cross(normal).normalized(), toe, normal)

func step(body: CharacterBody3D, forward: Vector3, rest: Vector3, phase: float, stride_length: float,
		speed: float, motion: float, tune: FpLegsTuning, dt: float) -> void:
	previous = current
	var velocity := MovementMath.horizontal(body.get_real_velocity())
	var reach := tune.plant_reach * smoothstep(0.0, 0.65, speed)
	var plant := clampf(2.0 * reach / stride_length, 0.12, 0.55)
	var curve := stride(phase, plant)
	var target := rest + velocity.normalized() * (reach * curve.x)
	var lock := phase < plant and reach > 0.01
	# Hold the last world contact for the stance phase. Drop it on a teleport.
	if lock and grounded and rest.distance_to(current.origin) < tune.plant_reach + SOLE:
		return
	var up := Vector3.UP * tune.step_probe
	var ray := PhysicsRayQueryParameters3D.create(target + up, target - up, 1)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(ray)
	var normal := body.get_floor_normal()
	if not hit.is_empty() and hit.normal.y > 0.62:
		normal = hit.normal
		target = hit.position
	else:
		lock = false
	if normal.y < 0.5:
		normal = Vector3.UP
	var lift := lerpf(tune.lift_walk, tune.lift_sprint, speed) * curve.y * motion
	target += Vector3.UP * lift * smoothstep(0.0, 0.5, speed)
	current = Transform3D(frame(forward, normal), target + normal * SOLE)
	if not ready or previous.origin.distance_squared_to(current.origin) > 1.0:
		previous = current
	elif not lock and speed < 0.15:
		current = previous.interpolate_with(current, 1.0 - exp(-dt * 18.0))
	grounded = lock
	ready = true

## Map two rest segments to the analytical ankle-knee-hip triangle.
func pose(hip: Vector3, alpha: float, weight: float) -> Transform3D:
	var shoe := previous.interpolate_with(current, alpha)
	var goal := shoe.affine_inverse() * hip
	var knee := EnemyFootIK.solve_knee(ANKLE, KNEE + Vector3.UP * 0.22, goal, LENGTH, LENGTH)
	var shin := Quaternion(Vector3.BACK, (knee - ANKLE).normalized())
	var thigh := Quaternion(Vector3.BACK, (goal - knee).normalized())
	_rig.set_bone_pose_rotation(0, Quaternion.IDENTITY.slerp(shin, weight))
	_rig.set_bone_pose_position(0, (ANKLE - shin * ANKLE) * weight)
	_rig.set_bone_pose_rotation(1, Quaternion.IDENTITY.slerp(thigh, weight))
	_rig.set_bone_pose_position(1, (knee - thigh * KNEE) * weight)
	return shoe
