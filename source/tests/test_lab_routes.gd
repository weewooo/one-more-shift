extends RefCounted
## Verify the collision of the two labs: a flat lane down the middle, a second one along the bench or the switch cabinets, and the
## furniture itself as cover. Until 2026-12-29 the side held ramps up to a bare deck with nothing on it.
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
		_check_lane(room, failures, 0.0)
		var side := 1.0 if id == &"lab_corridor" else -1.0
		_check_lane(room, failures, side * 1.0)
		_check_cover(room, failures, side, [-6.0] if side > 0.0 else [-4.45, -7.55])
		if side < 0.0 and not room._column_free(Vector3(-2.0, 0, -6.0), 0.08, 1.8):
			failures.append("the gap between the switch cabinets is closed")
		room.free()
	return failures

## Something to crouch behind, that one can still shoot over, and no slope anywhere.
func _check_cover(room: ChunkBase, failures: Array, side: float, places: Array) -> void:
	for z: float in places:
		if not room._solid_at(Vector3(side * 2.0, 0.6, z)) or room._solid_at(Vector3(side * 2.0, 1.4, z)):
			failures.append("%s has no cover at z %s" % [room.chunk_id, z])
	for c: Array in room._cols:
		var up := ((c[0] as Transform3D).affine_inverse().basis.y).normalized()
		if absf(up.y) > 0.05 and absf(up.y) < 0.995:
			failures.append("%s has a slope that leads nowhere" % room.chunk_id)
			return

func _check_lane(room: ChunkBase, failures: Array, x: float) -> void:
	for step in range(7, 54):
		var depth := step * 0.2
		var y := 0.0
		for dx: float in [-0.35, 0.0, 0.35]:
			var feet := Vector3(x + dx, y, -depth)
			if not room._solid_at(feet - Vector3.UP * 0.06):
				failures.append("%s lacks footing at %s" % [room.chunk_id, feet])
				return
			if not room._column_free(feet, y + 0.08, y + 1.8):
				failures.append("%s obstructs a standing player at %s" % [room.chunk_id, feet])
				return
