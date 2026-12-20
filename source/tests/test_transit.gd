extends RefCounted

const Routes := preload("res://tests/test_level_routes.gd")
const MAPS := [&"tram_depot", &"signal_tower"]

func run() -> Array:
	var failures: Array = []
	ChunkMats.warm()
	for id: StringName in MAPS:
		var scene := load("res://game/world/chunks/%s.tscn" % id) as PackedScene
		var room := scene.instantiate() as ChunkBase
		room.build_static()
		var detail := room.meta()
		var def := room.make_def(id, detail.biome, detail.weight, detail.tags)
		failures.append_array(Routes.check_def(def))
		if def.entries[0].type != ConnectorDef.STREET or def.exits[0].type != ConnectorDef.STREET:
			failures.append("%s disconnected street" % id)
		if room.stair_runs.size() < 2 or def.spawn_slots.size() < 6 or def.anchors.size() < 2 or def.cover_points.size() < 4:
			failures.append("%s insufficient encounters or vertical links" % id)
		var fixtures := 0
		for model in room.get_children():
			if model.scene_file_path.get_file() in ["platform_bench.glb", "signal_mast.glb"]:
				fixtures += 1
		if fixtures != (4 if id == &"tram_depot" else 5):
			failures.append("%s transit model count %d" % [id, fixtures])
		for step in room.stair_runs:
			var rise: Vector3 = step.b - step.a
			if rise.angle_to(Vector3.UP) < deg_to_rad(50):
				failures.append("%s steep flight %s" % [id, step.a])
		if not room.skipped_kits.is_empty():
			failures.append("%s dropped props %s" % [id,room.skipped_kits])
		room.free()
	return failures
