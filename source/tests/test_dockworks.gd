extends RefCounted

func run() -> Array:
	var failures: Array = []
	ChunkMats.warm()
	for id: StringName in [&"drydock", &"press_foundry"]:
		var room := (load("res://game/world/chunks/%s.tscn" % id) as PackedScene).instantiate() as ChunkBase
		room.build_static()
		var m := room.meta()
		var d := room.make_def(id, m.biome, m.weight, m.tags)
		failures.append_array(room.validate_geometry())
		failures.append_array(preload("res://tests/test_level_routes.gd").check_def(d))
		if room.skipped_kits.size() or d.spawn_slots.size() < 7 or d.cover_points.size() < 6:
			failures.append("%s furniture or spawn slots missing %s" % [id, room.skipped_kits])
		if d.anchors.size() < 2 or d.wallrun_surfaces < 2 or room.stair_runs.size() < 4:
			failures.append("%s traversal markers missing" % id)
		for p in d.anchors:
			if not room._solid_at(p + Vector3.UP * 0.05):
				failures.append("%s anchor unsupported at %s" % [id, p])
		for z: int in preload("res://tests/test_level_routes.gd").lane_breaks(room, -4.0, 4.0, -1, -51):
			failures.append("%s: no way through the middle at z=%d" % [id, z])
		room.free()
	return failures
