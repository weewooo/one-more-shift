extends SceneTree
## --headless --audio-driver Dummy --fixed-fps 120 -s res://tests/qa_soft_boundary.gd
var issues := []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	ChunkMats.warm()
	issues.append_array(load("res://tests/test_open_edge.gd").new().run())
	for id in ["roof_helipad", "quarry_edge"]:
		var room = load("res://game/world/chunks/%s.tscn" % id).instantiate()
		room.build_static()
		issues.append_array(room.validate_geometry())
		root.add_child(room)
		room.build_dynamic()
		var guard = room.get_node("Dynamic/SoftBoundary")
		var body = load("res://game/player/player.tscn").instantiate()
		root.add_child(body)
		body.health.auto_restart = false
		body.position = Vector3(17, 0.1, -26)
		for i in 60:
			await physics_frame
		if not body.is_on_floor() or not guard.warning.visible:
			issues.append(id + " apron unsupported or no warning")
		paused = true
		var clock: float = guard.remaining
		for i in 15:
			await process_frame
		if not is_equal_approx(guard.remaining, clock):
			issues.append(id + " countdown ran during pause")
		paused = false
		body.position = Vector3(12, 0.1, -26)
		await physics_frame
		await physics_frame
		if guard.warning.visible or guard.remaining != 5.0:
			issues.append(id + " failed to cancel")
		body.position = Vector3(17, 3, -26)
		await physics_frame
		await physics_frame
		body.grapple.phase = body.grapple.Phase.ATTACHED
		guard._physics_process(6.0)
		if guard.warning.visible or body.dead:
			issues.append(id + " attached aerial swing penalized")
		body.grapple.phase = body.grapple.Phase.IDLE
		body.position = Vector3(17, 0.1, -26)
		for i in 610:
			await physics_frame
			if body.dead:
				break
		if not body.dead:
			issues.append(id + " did not kill on timeout")
		print(id, " returned, paused, grappled, timed out ", body.dead)
		body.free()
		room.free()
		await process_frame
	print("SOFT BOUNDARY ", "PASS" if issues.is_empty() else issues)
	root.get_node("AudioDirector").quit_game(0 if issues.is_empty() else 1)
