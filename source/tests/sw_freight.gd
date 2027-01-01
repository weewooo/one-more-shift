extends "res://tests/smoke_stairs.gd"
## Real controller, no jumps. Run with --headless --audio-driver Dummy --fixed-fps 120.
const ROOM := preload("res://game/world/chunks/freight_terminal.tscn")

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	var room := ROOM.instantiate() as ChunkLvl
	room.build_static()
	var meta := room.meta()
	var def := room.make_def(room.chunk_id, meta.biome, meta.weight, meta.tags)
	fails.append_array(room.validate_geometry())
	fails.append_array(preload("res://tests/test_level_routes.gd").check_def(def))
	if not room.skipped_kits.is_empty():
		fails.append("missing freight props %s" % [room.skipped_kits])
	if def.entries.size() != 1 or def.exits.size() != 1 or def.entries[0].type != ConnectorDef.DOOR or def.exits[0].type != ConnectorDef.DOOR:
		fails.append("incorrect terminal connections")
	elif def.entries[0].pos.distance_to(def.exits[0].pos) != 56.0:
		fails.append("terminal span changed")
	if def.spawn_slots.size() != 12 or def.cover_points.size() < 12 or def.anchors.size() != 6 or room.stair_runs.size() != 6:
		fails.append("missing encounter slots, cover, anchors or ramps")
	add_child(room)
	room.build_dynamic()
	var lights := room.find_children("*", "OmniLight3D", true, false).size()
	room.clear_dynamic()
	room.build_dynamic()
	if lights != 13 or room.find_children("*", "OmniLight3D", true, false).size() != lights:
		fails.append("terminal lights lost or duplicated after pooling")
	await _wait(3)
	var state := get_world_3d().direct_space_state
	var sight := PhysicsRayQueryParameters3D.create(Vector3(0, 1.7, -1), Vector3(0, 3.25, -55.4), 1)
	if not state.intersect_ray(sight).is_empty():
		fails.append("exit obscured")
	for z in range(-39, -16):
		if not room._solid_at(Vector3(3, 1.36, z)):
			fails.append("missing flatcar deck at %d" % z)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	await _wait(4)
	for reverse in [false, true]:
		for i in room.stair_runs.size():
			await _walk("freight ramp", i, room.stair_runs[i], reverse, true)
		await _walk("main aisle", 0, {"a": Vector3(0, 0, -2), "b": Vector3(0, 0, -54), "width": 1.8}, reverse, true)
		await _walk("flatcar", 0, {"a": Vector3(3, 0, -8), "b": Vector3(3, 0, -48), "width": 1.1}, reverse, true)
		await _walk("transfer table", 0, {"a": Vector3(3, 1.4, -24.5), "b": Vector3(8.5, 1.4, -24.5), "width": 2.4}, reverse, true)
	_release()
	print("SW_FREIGHT routes=", runs, " cover=", def.cover_points.size(), " slots=", def.spawn_slots.size())
	print("SW_FREIGHT failures=", fails)
	AudioDirector.quit_game(0 if fails.is_empty() else 1)
