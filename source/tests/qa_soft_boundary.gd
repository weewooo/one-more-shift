extends Node
## --headless --audio-driver Dummy --fixed-fps 120 res://tests/qa_soft_boundary.tscn
var issues := []

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	ChunkMats.warm()
	issues.append_array(load("res://tests/test_open_edge.gd").new().run())
	for id in ["roof_helipad", "quarry_edge"]:
		var room = load("res://game/world/chunks/%s.tscn" % id).instantiate()
		room.build_static()
		issues.append_array(room.validate_geometry())
		get_tree().root.add_child(room)
		room.build_dynamic()
		var guard = room.get_node_or_null("Dynamic/SoftBoundary")
		# The rebuilt quarry has physical canyon walls instead of a timed apron.
		if id == "quarry_edge":
			if guard != null:
				issues.append(id + " unexpected timed boundary")
			await get_tree().physics_frame
			var space = room.get_world_3d().direct_space_state
			for side in [-1, 1]:
				var ray := PhysicsRayQueryParameters3D.create(Vector3(side * 14, 5, -26), Vector3(side * 28, 5, -26), 1)
				if space.intersect_ray(ray).is_empty():
					issues.append(id + " missing canyon wall " + str(side))
			room.free()
			continue
		if guard == null:
			issues.append(id + " missing timed boundary")
			room.free()
			continue
		# The parapet now ends at the outline. Support the test player outside it.
		var platform := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3, 0.2, 3)
		shape.shape = box
		platform.add_child(shape)
		platform.position = Vector3(17, -0.1, -9)
		room.add_child(platform)
		if guard.on_apron(Vector3(17, 0.1, -26)):
			issues.append(id + " playable east apron penalized")
		var body = load("res://game/player/player.tscn").instantiate()
		get_tree().root.add_child(body)
		body.health.auto_restart = false
		body.position = Vector3(17, 0.1, -9)
		for i in 60:
			await get_tree().physics_frame
		if not body.is_on_floor() or not guard.warning.visible:
			issues.append(id + " apron unsupported or no warning")
		get_tree().paused = true
		var clock: float = guard.remaining
		for i in 15:
			await get_tree().process_frame
		if not is_equal_approx(guard.remaining, clock):
			issues.append(id + " countdown ran during pause")
		get_tree().paused = false
		body.position = Vector3(12, 0.1, -26)
		await get_tree().physics_frame
		await get_tree().physics_frame
		if guard.warning.visible or guard.remaining != 5.0:
			issues.append(id + " failed to cancel")
		body.position = Vector3(17, 3, -9)
		await get_tree().physics_frame
		await get_tree().physics_frame
		body.grapple.phase = body.grapple.Phase.ATTACHED
		guard._physics_process(6.0)
		if guard.warning.visible or body.dead:
			issues.append(id + " attached aerial swing penalized")
		body.grapple.phase = body.grapple.Phase.IDLE
		body.position = Vector3(17, 0.1, -9)
		for i in 610:
			await get_tree().physics_frame
			if body.dead:
				break
		if not body.dead:
			issues.append(id + " did not kill on timeout")
		print(id, " returned, paused, grappled, timed out ", body.dead)
		body.free()
		room.free()
		await get_tree().process_frame
	print("SOFT BOUNDARY ", "PASS" if issues.is_empty() else issues)
	get_tree().root.get_node("AudioDirector").quit_game(0 if issues.is_empty() else 1)
