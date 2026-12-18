extends "res://tests/smoke_stairs.gd"
## Walk the haul road, dry gallery and pump trench both ways at both speeds.
func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = preload("res://game/player/player.tscn").instantiate() as Player
	add_child(player)
	var room := preload("res://game/world/chunks/pumphouse.tscn").instantiate() as ChunkBase
	room.build_static()
	var meta := room.meta()
	var def := room.make_def(room.chunk_id, meta.biome, meta.weight, meta.tags)
	fails.append_array(room.validate_geometry())
	fails.append_array(preload("res://tests/test_level_routes.gd").check_def(def))
	if not room.skipped_kits.is_empty():
		fails.append("Unplaced props: %s" % [room.skipped_kits])
	if def.entries.size() != 1 or def.exits.size() != 1 or def.entries[0].type != ConnectorDef.DOOR or def.exits[0].type != ConnectorDef.DOOR:
		fails.append("Expected two standard door sockets")
	elif def.entries[0].pos != Vector3.ZERO or def.exits[0].pos != Vector3(0, 0, -52):
		fails.append("Incorrect pump hall length or height")
	add_child(room)
	room.build_dynamic()
	await _wait(5)
	for x in [-0.85, 0.0, 0.85]:
		var sight := PhysicsRayQueryParameters3D.create(Vector3(x, 1.7, -0.5), Vector3(x, 1.7, -51.5), 1)
		if not get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			fails.append("Blocked through sightline at x=%s" % x)
	var paths := room.stair_runs.duplicate()
	paths.append({"a": Vector3(0, 0, -1.5), "b": Vector3(0, 0, -50.5), "width": 3.0})
	paths.append({"a": Vector3(7.7, 4, -13.5), "b": Vector3(7.7, 4, -38.5), "width": 2.8})
	paths.append({"a": Vector3(-5.6, -1.4, -18.5), "b": Vector3(-5.6, -1.4, -33.5), "width": 2.6})
	for pair in [[-17, -10], [-35, -42]]:
		paths.append({"a": Vector3(-5.6, -1.4, pair[0]), "b": Vector3(-5.6, 0, pair[1]), "width": 2.6})
	for i in paths.size():
		for down in [false, true]:
			for sprint in [true, false]:
				await _walk("pumphouse", i, paths[i], down, sprint)
	_release()
	room.free()
	for msg in fails:
		printerr("FAIL ", msg)
	print("PUMPHOUSE: %d walks, %d failures" % [runs, fails.size()])
	AudioDirector.quit_game(0 if fails.is_empty() and runs == 28 else 1)
