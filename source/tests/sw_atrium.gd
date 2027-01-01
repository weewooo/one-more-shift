extends "res://tests/smoke_stairs.gd"
## Exercise all six stair flights, the mirrored lobby escalator and every dispatch exit with real player physics.

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	await _wait(5)
	for id in [&"atrium_hall", &"atrium_rise", &"atrium_sink"]:
		var start := runs
		var room := (load(ChunkLibrary.scene_path(id)) as PackedScene).instantiate() as ChunkBase
		room.build_static()
		add_child(room)
		await _wait(2)
		for issue in room.validate_geometry():
			fails.append("%s: %s" % [id, issue])
		if not room.skipped_kits.is_empty():
			fails.append("%s: dropped props %s" % [id, room.skipped_kits])
		for x in [-0.9, 0.0, 0.9]:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 1.65, -1), Vector3(x, 1.65, -47), 1)
			if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				fails.append("%s: blocked central sightline x=%s" % [id, x])
		var routes := room.stair_runs.duplicate()
		var escalator: Dictionary = routes[0].duplicate()
		escalator.a.x *= -1.0
		escalator.b.x *= -1.0
		escalator.width = 3.4
		routes.append(escalator)
		routes.append({"a": Vector3(0, 0, -5), "b": Vector3(0, 0, -11.8), "width": 2.8})
		for p in [Vector3(0, 0, -7.91), Vector3(0, 0, -9.1)]:
			var probe := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.4, p + Vector3.DOWN * 0.4, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(probe)
			if hit.is_empty() or absf(hit.position.y - p.y) > 0.035:
				fails.append("%s: wrong collision under the parcel hall apron at %s" % [id, p])
		var exit_pos := (room._ext[0] as ConnectorDef).pos
		if room.bounds.size.z != 48.0 or exit_pos.z != -48.0:
			fails.append("%s: expected a 48 m hall and dispatch exit" % id)
		routes.append({"a": Vector3(exit_pos.x, exit_pos.y, -36.5), "b": Vector3(exit_pos.x, exit_pos.y, -46.5), "width": 2.4})
		if exit_pos.x != signf(exit_pos.y) * 5:
			fails.append("%s: wrong exit side" % id)
		for x in [-11.72, 11.72]:
			routes.append({"a": Vector3(x, 0, -12.0), "b": Vector3(x, 0, -24.9), "width": 2.45})
		routes.append({"a": Vector3(-8.75, 5, -18), "b": Vector3(8.75, 5, -18), "width": 2.48})
		for i in routes.size():
			for offset in [0.0, -0.7, 0.7]:
				var lane: Dictionary = routes[i].duplicate()
				var side: Vector3 = (lane.b - lane.a).cross(Vector3.UP).normalized()
				lane.a += side * offset
				lane.b += side * offset
				for down in [false, true]:
					for sprint in [true, false]:
						await _walk("%s x%+.1f" % [id, offset], i, lane, down, sprint)
		room.queue_free()
		await get_tree().process_frame
		print("%s: %d walks" % [id, runs - start])
	_release()
	player.queue_free()
	await _wait(2)
	for issue in fails:
		printerr("FAIL " + issue)
	print("ATRIUM: %d walks, %d issues" % [runs, fails.size()])
	AudioDirector.quit_game(0 if fails.is_empty() and runs == 408 else 1)
