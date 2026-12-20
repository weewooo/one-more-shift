extends RefCounted

func run() -> Array:
	var failures := []
	var basis := Basis(Vector3.BACK, PI * 0.5)
	var xf := Transform3D(basis, Vector3(3, 5, 6))
	var pivot := EnemyPhysical.pin_axis(xf, 0.06, 0.4, Vector3(2, 5, 7))
	if not pivot.is_equal_approx(Vector3(2.86, 5, 6)):
		failures.append("Rotated capsule catch must reach the near end of the actual limb")
	if not EnemyPhysical.pin_axis(xf, 0.1, 0.2, Vector3.ZERO).is_equal_approx(xf.origin):
		failures.append("Spherical contact must not invent an axis offset")
	var v := Vector3(1, -2, -15)
	if not EnemyPhysical.catch_velocity(v, Vector3.BACK, 1, true).is_zero_approx():
		failures.append("Captured joint must arrest incoming translation")
	var trailing := EnemyPhysical.catch_velocity(v, Vector3.BACK, 1, false)
	if trailing.x <= 0.0 or trailing.y >= 0.0 or trailing.z >= 0.0 or trailing.length() >= 3.0:
		failures.append("Unbound limbs need bounded follow-through")
	if not EnemyPhysical.catch_velocity(v * 0.25, Vector3.BACK, 0.25, false).is_equal_approx(trailing * 0.25):
		failures.append("Spike catch must follow the victim clock")
	return failures

## Run from the hazard integration scene after the autoloads have started.
## No supporting floor. A valid joint handle alone cannot make this pass.
func verify_live(host: Node) -> Array:
	var failures := []
	var scene := Node3D.new()
	host.add_child(scene)
	var tree := host.get_tree()
	var actor := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	actor.ai_enabled = false
	actor.position = Vector3(2, 5, 0)
	scene.add_child(actor)
	for i in 3:
		await tree.physics_frame
	Launch.launch(actor, Vector3(0, 0.3, -6), {"tags": ["lash"]})
	for i in 2:
		await tree.physics_frame
	var trap := (load("res://game/world/hazards/spike_wall.tscn") as PackedScene).instantiate() as Hazard
	var hit := actor.physical.aim_point()
	trap.position = hit + Vector3.FORWARD * 0.48
	scene.add_child(trap)
	var phys := actor.physical
	if not trap.try_kill(actor, hit) or not phys.is_pinned():
		failures.append("Spike kill did not attach the airborne victim")
	else:
		var expected := trap.to_local(hit)
		expected.z = trap.size.z * 0.5
		if phys._wall_pivot.distance_to(expected) > 0.085 or trap.get_node_or_null("CaughtBarb") == null:
			failures.append("Attachment missed the struck point")
		var worst := 0.0
		for i in ceili(Engine.physics_ticks_per_second * 1.15):
			await tree.physics_frame
			if i >= 5:
				worst = maxf(worst, phys.pin_error())
		if worst > 0.12 or not trap.is_armed() or actor.can_be_targeted():
			failures.append("Unsupported victim detached or became targetable after reset. Drift %.3f m" % worst)
		for bone in phys.bones:
			if bone.collision_layer != EnemyPhysical.CORPSE_LAYER or bone.collision_mask != EnemyRig.MASK_RAG:
				failures.append("Pinned corpse must only receive weapon rays and world contact")
				break
		if not phys.is_pinned() or not is_instance_valid(phys._pin_bone):
			failures.append("Lost the actual attachment before a weapon hit")
			scene.queue_free()
			await tree.process_frame
			return failures
		var point := phys._pin_bone.to_global(phys._bone_pivot)
		var ray := PhysicsRayQueryParameters3D.create(point + Vector3.BACK * 1.5, point + Vector3.FORWARD * 0.2,
			1 | 2 | EnemyPhysical.CORPSE_LAYER)
		var result := scene.get_world_3d().direct_space_state.intersect_ray(ray)
		if not result.get("collider") is PhysicalBone3D:
			failures.append("Wall occluded the pinned body from a frontal weapon ray")
		else:
			var struck := {}
			var gun := load("res://game/data/weapons/pump.tres") as WeaponDef
			EnemyPhysical.hit_corpse(result.collider, result, Vector3.FORWARD, gun, struck)
			for i in 8:
				await tree.physics_frame
			if not struck.has(actor) or trap.kills != 1 or phys.pin_error() > 0.12:
				failures.append("Postmortem hit broke retention or repeated the kill")
		trap.queue_free()
		for i in 2:
			await tree.physics_frame
		if phys.is_pinned() or phys._pin_bone != null:
			failures.append("Evicted anchor retained the victim")
	scene.queue_free()
	await tree.process_frame
	return failures
