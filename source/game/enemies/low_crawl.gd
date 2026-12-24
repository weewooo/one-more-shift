extends RefCounted
## Presses the trunk of a crawling body down to the floor on top of the keyed crawl (task LIMBS): the hands stay where the clip put them,
## the elbows bend, the head looks up again. Without arms the chest lies on the floor. No state.
const P := EnemyRig.P

## `drop` = how far the trunk comes down (rad), `free` = &"Left" / &"Right" for an arm that aims and must not be put back on the floor.
static func press(sk: Skeleton3D, drop: float, free := &"", gone := {}) -> void:
	var spine := sk.find_bone(P + "Spine")
	var chest := sk.get_bone_global_pose(sk.find_bone(P + "Neck")).origin - sk.get_bone_global_pose(spine).origin
	var flat := chest.slide(Vector3.UP)
	if flat.length() < 0.05 or chest.y <= 0.0:
		return
	drop = minf(drop, atan2(chest.y, flat.length()))      # never through the floor
	var axis := Vector3.UP.cross(flat).normalized()
	var hands := {}
	for side: String in ["Left", "Right"]:
		if StringName(side) != free and not gone.has(&"l_arm" if side == "Left" else &"r_arm"):
			hands[side] = sk.get_bone_global_pose(sk.find_bone(P + side + "Hand"))
	EnemyLook.rotate_bone(sk, spine, axis, drop)
	EnemyLook.rotate_bone(sk, sk.find_bone(P + "Neck"), axis, -drop * 0.8)
	for side: String in hands:
		var up := sk.find_bone(P + side + "Arm")
		var low := sk.find_bone(P + side + "ForeArm")
		var hand := sk.find_bone(P + side + "Hand")
		var was: Transform3D = hands[side]
		var h := sk.get_bone_global_pose(up).origin
		var k := sk.get_bone_global_pose(low).origin
		var out := (h - sk.get_bone_global_pose(spine).origin).slide(flat.normalized()).slide(Vector3.UP).normalized()
		var bend := h.lerp(was.origin, 0.5) + (out + Vector3.UP * 0.35) * 0.3      # elbows out to the side, off the floor
		var nk := EnemyFootIK.solve_knee(h, bend, was.origin, (k - h).length(), (sk.get_bone_global_pose(hand).origin - k).length())
		_aim(sk, up, k - h, nk - h)
		k = sk.get_bone_global_pose(low).origin
		_aim(sk, low, sk.get_bone_global_pose(hand).origin - k, was.origin - k)
		var arm := sk.get_bone_global_pose(low).basis.orthonormalized()
		sk.set_bone_pose_rotation(hand, (arm.transposed() * was.basis.orthonormalized()).get_rotation_quaternion())

static func _aim(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return
	var q := Quaternion(from.normalized(), to.normalized())
	if q.get_axis().is_finite() and q.get_angle() > 0.0005:
		EnemyLook.rotate_bone(sk, bone, q.get_axis(), q.get_angle())
