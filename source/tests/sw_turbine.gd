extends Node3D
## Static shell, all combat spawns, both landings per flight and a clear aisle at player height.

func _ready() -> void:
	ChunkMats.warm()
	var room := preload("res://game/world/chunks/turbine_hall.tscn").instantiate() as ChunkLvl
	room.build_static()
	var meta := room.meta()
	var def := room.make_def(room.chunk_id, meta.biome, meta.weight, meta.tags)
	var errors := room.validate_geometry()
	errors.append_array(preload("res://tests/test_level_routes.gd").check_def(def))
	if def.bounds.size.z != 56 or def.entries.size() != 1 or def.exits.size() != 1 \
			or def.entries[0].pos != Vector3.ZERO or def.exits[0].pos != Vector3(0, 0, -56) \
			or def.entries[0].type != ConnectorDef.DOOR or def.exits[0].type != ConnectorDef.DOOR:
		errors.append("Incorrect turbine hall portals")
	if room.stair_runs.size() != 8 or def.spawn_slots.size() != 10 or def.cover_points.size() < 12:
		errors.append("Incomplete stairs, spawn or cover metadata")
	if not room.skipped_kits.is_empty():
		errors.append("Dropped props %s" % [room.skipped_kits])
	add_child(room)
	for i in 3:
		await get_tree().physics_frame
	var state := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(0, 1.65, -1), Vector3(0, 3.2, -55.5), 1)
	if not state.intersect_ray(ray).is_empty():
		errors.append("Exit cannot be seen from the entrance")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	for span in [[0, 0, -1, -55], [-10.3, 4, -11.5, -44.5], [3.2, 1.1, -9.5, -18.5],
			[-3.2, 1.1, -23.5, -32.5], [3.2, 1.1, -37.5, -46.5]]:
		var start := Vector3(span[0], span[1] + 0.93, span[2])
		query.transform = Transform3D(Basis.IDENTITY, start)
		query.motion = Vector3(0, 0, span[3] - span[2])
		if not state.intersect_shape(query, 1).is_empty() or state.cast_motion(query)[0] < 1:
			errors.append("Blocked path from %s" % start)
		for i in 20:
			var feet := start + query.motion * (i / 19.0) - Vector3.UP * 0.98
			if not room._solid_at(feet):
				errors.append("Missing floor at %s" % feet)
				break
	for issue in errors:
		printerr("SW_TURBINE ", issue)
	print("SW_TURBINE ", "PASS" if errors.is_empty() else "FAIL", " errors=", errors.size())
	AudioDirector.quit_game(0 if errors.is_empty() else 1)
