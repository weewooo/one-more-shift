extends RefCounted
## Verify the collision under the two elevated lab routes and the shared flat lane.
## Sample the middle and both edges of a standing player's 0.7 m footprint.
const Routes := preload("res://tests/test_level_routes.gd")

func run() -> Array:
	var failures := []
	ChunkMats.warm()
	for id in [&"lab_corridor", &"lab_relay"]:
		var path := ChunkLibrary.scene_path(id)
		if not ChunkLibrary.IDS.has(id) or not ResourceLoader.exists(path):
			failures.append("%s is missing from the chunk library" % id)
			continue
		var room := (load(path) as PackedScene).instantiate() as ChunkBase
		room.build_static()
		var meta := room.meta()
		if room.chunk_id != id or meta.biome != &"lab" or not meta.tags.has("lane"):
			failures.append("%s must be a lab lane" % id)
		failures.append_array(Routes.check_def(room.make_def(id, meta.biome, meta.weight, meta.tags)))
		for issue in room.validate_geometry():
			failures.append("%s: %s" % [id, issue])
		if not room.skipped_kits.is_empty():
			failures.append("%s dropped equipment %s" % [id, room.skipped_kits])
		_check_lane(room, failures, 0.0, 0.0, 0.0)
		if id == &"lab_corridor":
			_check_lane(room, failures, 1.55, 0.72, 2.7)
		else:
			_check_lane(room, failures, -1.55, 1.0, 2.2)
		room.free()
	return failures

func _check_lane(room: ChunkBase, failures: Array, x: float, height: float, ramp: float) -> void:
	for step in range(7, 54):
		var depth := step * 0.2
		var end_distance := minf(depth, 12.0 - depth)
		var y := 0.0
		if height > 0.0:
			y = height * clampf((end_distance - 1.6) / ramp, 0.0, 1.0)
		# Relay has two separate platforms. Its landing gap must remain open to floor level.
		if room.chunk_id == &"lab_relay" and end_distance > 5.1:
			y = 0.0
		for dx: float in [-0.35, 0.0, 0.35]:
			var feet := Vector3(x + dx, y, -depth)
			if not room._solid_at(feet - Vector3.UP * 0.06):
				failures.append("%s lacks footing at %s" % [room.chunk_id, feet])
				return
			if not room._column_free(feet, y + 0.08, y + 1.8):
				failures.append("%s obstructs a standing player at %s" % [room.chunk_id, feet])
				return
