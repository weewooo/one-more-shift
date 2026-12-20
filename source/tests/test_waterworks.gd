extends RefCounted

const Routes := preload("res://tests/test_level_routes.gd")

func run() -> Array:
	ChunkMats.warm()
	var failures := []
	for id in [&"pumping_station", &"water_treatment"]:
		var room := ChunkLibrary.build_node(load(ChunkLibrary.scene_path(id)))
		if room == null:
			failures.append("Could not build %s" % id)
			continue
		var m := room.meta()
		var def := room.make_def(id, m.biome, m.weight, m.tags)
		failures.append_array(room.validate_geometry())
		failures.append_array(Routes.check_def(def))
		if room.chunk_id != id or room.stair_runs.size() != 4 or def.spawn_slots.size() < 10 or def.cover_points.size() < 8:
			failures.append("%s has %d stairs, %d slots and %d cover positions" % [id,room.stair_runs.size(),def.spawn_slots.size(),def.cover_points.size()])
		for p in def.anchors:
			if not room._solid_at(p + Vector3.UP * 0.06):
				failures.append("%s grapple mark has no solid" % id)
		if not room.skipped_kits.is_empty():
			failures.append("%s: misplaced kit %s" % [id, room.skipped_kits])
		room.free()
	return failures
