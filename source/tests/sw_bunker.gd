extends "res://tests/smoke_stairs.gd"
## Verify the three-level route with real player physics and both live hazard bodies.

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = preload("res://game/player/player.tscn").instantiate() as Player
	add_child(player)
	var room := preload("res://game/world/chunks/bunker_exchange.tscn").instantiate() as ChunkLvl
	room.build_static()
	var meta := room.meta()
	var def := room.make_def(room.chunk_id, meta.biome, meta.weight, meta.tags)
	fails.append_array(room.validate_geometry())
	fails.append_array(preload("res://tests/test_level_routes.gd").check_def(def))
	if def.entries.size() != 1 or def.exits.size() != 1 or def.entries[0].type != ConnectorDef.DOOR or def.exits[0].type != ConnectorDef.DOOR:
		fails.append("Expected two standard door sockets")
	elif def.entries[0].pos != Vector3.ZERO or def.exits[0].pos != Vector3(0, 0, -52):
		fails.append("Unexpected bunker length or level")
	if not def.has_tag("hub") or not def.has_tag("vroute") or def.spawn_slots.size() != 10 or def.cover_points.is_empty():
		fails.append("Missing combat or three-level route data")
	add_child(room)
	room.build_dynamic()
	await _wait(5)
	for node in ["Dynamic/ScrapRoller", "Dynamic/SpikeWall"]:
		var trap := room.get_node_or_null(node) as StaticBody3D
		if trap == null or trap.get_shape_owners().is_empty():
			fails.append("Missing collision at " + node)
	var space := get_world_3d().direct_space_state
	for x: float in [-0.85, 0.0, 0.85]:
		var sight := PhysicsRayQueryParameters3D.create(Vector3(x, 1.7, -0.5), Vector3(x, 1.7, -51.5), 1)
		if not space.intersect_ray(sight).is_empty():
			fails.append("Obstructed surface road at x=%s" % x)
	var paths := room.stair_runs.duplicate()
	_add_route(paths, Vector3(-6, 0, -6), Vector3(-6, -4, -16))
	_add_route(paths, Vector3(0, 0, -1.5), Vector3(0, 0, -50.5))
	for x: float in [-6, 6]:
		_add_route(paths, Vector3(x, -4, -18.8), Vector3(x, -4, -33.4))
	for z: float in [-18.7, -32.9]:
		_add_route(paths, Vector3(-6, -4, z), Vector3(6, -4, z))
	_add_route(paths, Vector3(-12, 4.2, -17.5), Vector3(-12, 4.2, -26))
	_add_route(paths, Vector3(12, 4.2, -26), Vector3(12, 4.2, -34.5))
	_add_route(paths, Vector3(-12, 4.2, -18.2), Vector3(-6, 4.2, -18.2))
	_add_route(paths, Vector3(12, 4.2, -33.8), Vector3(6, 4.2, -33.8))
	_add_route(paths, Vector3(-12, 4.2, -26), Vector3(12, 4.2, -26))
	for i in paths.size():
		for down in [false, true]:
			for sprint in [true, false]:
				await _walk("bunker", i, paths[i], down, sprint)
	for dir: float in [-1, 1]:
		await _jump_off(dir)
	_release()
	if runs != 56:
		fails.append("Expected 56 walks")
	var hazards: Array = []
	for h in def.hazard_slots:
		hazards.append(h.kind)
	if hazards.size() != 4 or hazards.count(&"barrel") != 2 or not hazards.has(&"roller") or not hazards.has(&"spikes"):
		fails.append("Expected two barrels, one roller and one spike wall, got %s" % [hazards])
	room.free()
	for msg in fails:
		printerr("FAIL ", msg)
	print("SW-BUNKER %s %d walks, 2 jumps, 3 sightlines, %d failures" % ["PASS" if fails.is_empty() else "FAIL", runs, fails.size()])
	AudioDirector.quit_game(0 if fails.is_empty() else 1)

func _add_route(paths: Array, a: Vector3, b: Vector3) -> void:
	paths.append({"a": a, "b": b, "width": 2.4})

func _jump_off(dir: float) -> void:
	_release()
	player.global_position = Vector3(0, 4.35, -26 + dir * 0.8)
	player.velocity = Vector3.ZERO
	player.camera_rig.yaw = 0.0 if dir < 0 else PI
	player.reset_physics_interpolation()
	await _wait(20)
	if not player.is_on_floor() or absf(player.global_position.y - 4.2) > 0.12:
		fails.append("No jump takeoff surface at %s" % player.global_position)
	Input.action_press("move_forward")
	await _wait(15)
	Input.action_press("jump")
	await _wait(5)
	Input.action_release("jump")
	await _wait(180)
	if not player.is_on_floor() or absf(player.global_position.y) > 0.12 or (player.global_position.z + 26) * dir < 3.0:
		fails.append("Jump from bridge missed the yard at %s" % player.global_position)
	_release()
