extends "res://tests/smoke_stairs.gd"
## Exercise the stairs, bridges, basement ramps and ground routes with the same player as the full smoke.
func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = preload("res://game/player/player.tscn").instantiate() as Player
	add_child(player)
	var court := preload("res://game/world/chunks/street_courtyard.tscn").instantiate() as ChunkBase
	court.build_static()
	add_child(court)
	await _wait(5)
	fails.append_array(court.validate_geometry())
	var meta := court.meta()
	var def := court.make_def(court.chunk_id, meta.biome, meta.weight, meta.tags)
	fails.append_array(preload("res://tests/test_level_routes.gd").check_def(def))
	if not court.skipped_kits.is_empty():
		fails.append("Unplaced props: %s" % [court.skipped_kits])
	# Five trees share the same canopy mesh across the courtyard and workshop cells.
	var crown := court.get_node_or_null("Vegetation/canopy_0") as MultiMeshInstance3D
	var clumps := 0
	if crown:
		for batch in crown.get_parent().get_children():
			if batch.multimesh.mesh == crown.multimesh.mesh:
				clumps += batch.multimesh.instance_count
	if clumps < 15:
		fails.append("Missing a tree or sapling canopy")
	court.build_dynamic()
	await _wait(3)
	var sight := PhysicsRayQueryParameters3D.create(Vector3(0, 1.7, -1), Vector3(0, 1.7, -49), 1)
	if not get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
		fails.append("The gate is hidden from the entrance at eye height")
	if court.stair_runs.size() != 8:
		fails.append("Expected eight courtyard stair flights")
	if court.bounds.size.z != 50.0 or (court._ext[0] as ConnectorDef).pos != Vector3(0, 0, -50):
		fails.append("Expected a 50 m courtyard including the repair bay")
	var paths := court.stair_runs.duplicate()
	for p in [Vector3(11, 4, -9.5), Vector3(11, 8, -12)]:
		paths.append({"a": p, "b": Vector3(-p.x, p.y, p.z), "width": 2.2})
	for x in [-5.5, 5.5]:
		paths.append({"a": Vector3(x, -4.2, -14), "b": Vector3(x, 0, -4), "width": 3.0})
	for p in [Vector3(0, -0.16, -5.9), Vector3(0, 0.18, -9.1)]:
		var probe := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.4, p + Vector3.DOWN * 0.4, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(probe)
		if hit.is_empty() or absf(hit.position.y - p.y) > 0.035:
			fails.append("Wrong collision on the courtyard entrance at %s" % p)
	for x in [-0.55, 0.0, 0.55]:
		paths.append({"a": Vector3(x, 0, -2), "b": Vector3(x, 0, -13), "width": 2.0})
	for x in [-2.3, 2.3]:
		paths.append({"a": Vector3(x, 0, -13), "b": Vector3(x, 0, -24), "width": 1.4})
	paths.append({"a": Vector3(0, 0, -23), "b": Vector3(0, 0, -36.5), "width": 2.0})
	paths.append({"a": Vector3(0, 0, -36.5), "b": Vector3(0, 0, -48.4), "width": 2.0})
	paths.append({"a": Vector3(1.5, 0, -44.25), "b": Vector3(17.4, 0, -44.25), "width": 2.0})
	for x in [-16.9, 16.9]:
		for y in [0.0, 4.0, 8.0]:
			paths.append({"a": Vector3(x, y, -6.6), "b": Vector3(x, y, -30.9), "width": 2.34})
	for x in [-9.55, 12.35]:
		paths.append({"a": Vector3(x, 0, -33.4), "b": Vector3(x, 0, -38.24), "width": 2.25})
	for i in paths.size():
		for dx in ([-0.55, 0.0, 0.55] if i < court.stair_runs.size() else [0.0]):
			var lane: Dictionary = paths[i].duplicate()
			lane.a.x += dx
			lane.b.x += dx
			for down in [false, true]:
				for sprint in [true, false]:
					await _walk("street_courtyard x%+.2f" % dx, i, lane, down, sprint)
	_release()
	court.clear_dynamic()
	court.queue_free()
	for msg in fails:
		printerr("FAIL ", msg)
	print("COURTYARD: %d walks, %d failures" % [runs, fails.size()])
	AudioDirector.quit_game(0 if fails.is_empty() and runs == 176 else 1)
