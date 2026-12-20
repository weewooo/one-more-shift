extends RefCounted
## Pure motion checks and an integrated play(tree) probe for the real infected rig.
const Hunt := preload("res://game/enemies/infected_hunt.gd")

func run() -> Array:
	var failures := []
	var previous := INF
	for frame in 121:
		var depth := Hunt.rise_depth(float(frame) / 120.0)
		if depth > previous + 0.00001 or depth < -0.00001 or not is_finite(depth):
			failures.append("Hatch rise reversed direction or left its limits")
			break
		previous = depth
	if Hunt.rise_depth(0.0) < 1.65 or Hunt.rise_depth(0.50) < 0.45 or not is_zero_approx(previous):
		failures.append("Entry must begin below ground and end at floor height")
	return failures

func _actor(parent: Node3D) -> Rifleman:
	var actor := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	actor.variant = &"infected"
	actor.ai_enabled = false
	parent.add_child(actor)
	actor.set_physics_process(false)
	return actor

func play(tree: SceneTree) -> Array:
	var failures := []
	var room := Node3D.new()
	room.position = Vector3(90, 2, 90)
	tree.root.add_child(room)
	var spot := room.global_position
	for fatal in [false, true]:
		var e := _actor(room)
		e.enter_ground(spot, spot + Vector3.RIGHT * 8.0, 1.0)
		if not e.is_rising() or e.collision_layer != 0 or (-e.global_basis.z).dot(Vector3.RIGHT) < 0.99:
			failures.append("Wrong facing or invisible blocking capsule at rise start")
		var shin := e.skeleton.get_node("HitRightLeg/Hitbox") as Hitbox
		if shin.collision_layer != 0 or shin.is_in_group(&"aim_target"):
			failures.append("Buried legs attracted shots")
		for i in 60:
			e._physics_process(1.0 / 120.0)
		await tree.physics_frame
		await tree.physics_frame
		var chest := e.skeleton.get_node("HitSpine2/Hitbox") as Hitbox
		var pos := (chest.get_child(0) as CollisionShape3D).global_position
		var query := PhysicsRayQueryParameters3D.create(pos + Vector3.RIGHT, pos - Vector3.RIGHT, 2)
		query.collide_with_areas = true
		var contact := e.get_world_3d().direct_space_state.intersect_ray(query)
		var hb := contact.get("collider") as Hitbox
		if hb == null or hb.damageable != e.damageable or pos.y <= spot.y or not e.is_rising() or e._melee_t > 0.0:
			failures.append("Half-emerged torso must be shootable without attacking")
		else:
			hb.apply_hit(9999.0 if fatal else 2.0, {"source": "bullet", "point": contact.position, "dir": Vector3.LEFT})
		if fatal:
			if not e.is_dead() or e.is_rising() or e.physical.simulating:
				failures.append("Buried death left the entry active or simulated underground")
			e._physics_process(0.5)
			if not e.is_queued_for_deletion():
				failures.append("Interrupted rise did not retire the corpse")
		else:
			for i in 61:
				if e.is_rising():
					e._physics_process(1.0 / 120.0)
			if e.is_rising() or e.collision_layer != 8 or shin.collision_layer != 2 or e.is_dead():
				failures.append("Rise failed to restore living movement and hitboxes")
			if not is_equal_approx(e._model.position.y, e._model_base_y):
				failures.append("Model retained a buried offset")
			e.queue_free()
		await tree.process_frame
	var climber := _actor(room)
	climber.enter_window(spot, spot + Vector3.FORWARD * 2.5, 0.9)
	if not climber.is_entering_window() or climber.is_rising():
		failures.append("Window entry was replaced by the ground route")
	room.queue_free()
	return failures
