extends "res://tests/smoke_stairs.gd"
## Run with --headless --audio-driver Dummy --fixed-fps 120 res://tests/sw_sky_routes.tscn.

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	await _wait(5)
	for id in ["street_segment", "street_gate", "roof_access", "roof_descent", "rooftop_run_a", "rooftop_run_b"]:
		var chunk := (load("res://game/world/chunks/%s.tscn" % id) as PackedScene).instantiate() as ChunkBase
		chunk.build_static()
		for issue in chunk.validate_geometry():
			fails.append("%s %s" % [id, issue])
		var lengths := {"street": 52.0, "a": 36.0, "b": 38.0}
		if lengths.has(chunk.variant):
			var length_m: float = lengths[chunk.variant]
			if chunk.bounds.position.z != -length_m or chunk._ext.size() != 1 or chunk._ext[0].pos != Vector3.FORWARD * length_m:
				fails.append("%s exit or bounds do not reach %.1f m" % [id, length_m])
		var skyline_size := chunk._sky_groups.size()
		var hidden := chunk.skyline_avoid([AABB(Vector3(-80, -1, -190), Vector3(160, 10, 100))])
		chunk.skyline_avoid([])
		if chunk._sky_groups.size() != skyline_size or not chunk._sky_hidden.is_empty():
			fails.append("%s skyline changed on reuse" % id)
		if chunk.variant in ["street", "a", "b"] and hidden < 7:
			fails.append("%s horizon does not clear a crossing route" % id)
		add_child(chunk)
		chunk.build_dynamic()
		await _wait(3)
		for s in chunk._slots:
			if not chunk._marker_ok(s.pos) or not chunk.bounds.has_point(s.pos):
				fails.append("%s invalid spawn at %s" % [id, s.pos])
		for i in chunk.stair_runs.size():
			for down in [false, true]:
				await _walk(id, i, chunk.stair_runs[i], down, true)
		if chunk.variant in ["a", "b", "street", "gate"]:
			var end := chunk.bounds.position.z + 1.0
			var lane := 1.5 if chunk.variant == "street" else 0.0
			await _walk(id + " centre", 0, {"a": Vector3(lane, 0, -1.5), "b": Vector3(lane, 0, end), "width": 1.6}, false, true)
		if chunk.variant == "street":
			for down in [false, true]:
				await _walk(id + " crossing", 0, {"a": Vector3(-11, 0, -48), "b": Vector3(11, 0.15, -48), "width": 2.8}, down, true)
			await _walk(id + " gallery", 0, {"a": Vector3(-7.6, 4.15, -48), "b": Vector3(-12, 4.15, -48), "width": 3.0}, false, true)
			await _walk(id + " depot", 0, {"a": Vector3(10.2, 0.15, -42), "b": Vector3(10.2, 0.15, -49.8), "width": 2.0}, false, true)
		if chunk.variant in ["a", "b"]:
			var b := chunk.variant == "b"
			var sgn := 1.0 if b else -1.0
			var edge := chunk.bounds.position.z
			await _walk(id + " service", 0, {"a": Vector3(sgn * 4.3, 0, edge + 10), "b": Vector3(sgn * 4.3, 0, edge + 1.5), "width": 2.6}, false, true)
			await _walk(id + " upper", 0, {"a": Vector3(sgn * 7.7, 4.5, edge + 3), "b": Vector3(sgn * 4.6, 4.5, edge + 3), "width": 2.0}, false, true)
			var x := -7.0 if b else 8.0
			var foot := Vector3(x, -4.8 if b else -5.0, -5.5)
			var top := Vector3(x, 0, -13.0 if b else -11.0)
			# Miss the bridge on either side while falling fast. The lower roof must catch the player.
			for side in [-1, 1]:
				_release()
				player.global_position = Vector3(side * 2.0, 0.15, (top.z - 5.0) * 0.5)
				player.velocity = Vector3.DOWN * 30.0
				player.reset_physics_interpolation()
				await _wait(45)
				if not player.is_on_floor() or absf(player.global_position.y - foot.y) > 0.1:
					fails.append("%s missed lower roof at %s" % [id, player.global_position])
			await _walk(id + " ramp", 0, {"a": foot, "b": top, "width": 2.0}, false, false)
			await _walk(id + " landing", 0, {"a": top, "b": top + Vector3.FORWARD * (2.0 if b else 1.5), "width": 2.0}, false, false)
		chunk.free()
	_release()
	for msg in fails:
		printerr("FAIL ", msg)
	print("Skyline: %d routes, 4 drops, %d failures" % [runs, fails.size()])
	player.queue_free()
	await _wait(2)
	AudioDirector.quit_game(0 if fails.is_empty() else 1)
