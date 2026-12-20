extends RefCounted

func run() -> Array:
	var failures := []
	var look := EnemyLook.new()
	for scene: PackedScene in [preload("res://assets/characters/mercenary.glb"), preload("res://assets/characters/mercenary_b.glb")]:
		var body := scene.instantiate() as Node3D
		var sk := body.find_child("Skeleton3D", true, false) as Skeleton3D
		look.setup(sk, body)
		var head := sk.find_bone("mixamorig_Head")
		var top := sk.find_bone("mixamorig_HeadTop_End")
		var rest := (sk.get_bone_global_rest(top).origin - sk.get_bone_global_rest(head).origin).normalized()
		for angle in [0.0, 0.1, 0.9, -0.65]:
			sk.reset_bone_poses()
			EnemyLook.rotate_bone(sk, head, Vector3.RIGHT, angle)
			var pose := (sk.get_bone_global_pose(top).origin - sk.get_bone_global_pose(head).origin).normalized()
			var expected := rad_to_deg(pose.angle_to(rest))
			if absf(look.level_head(180.0) - expected) > 0.001:
				failures.append("cached bind direction changed the measured lean")
			if absf(look.level_head(14.0) - minf(expected, 14.0)) > 0.001 or look.level_head(180.0) > 14.01:
				failures.append("head correction failed after pose change")
		body.free()
	return failures
