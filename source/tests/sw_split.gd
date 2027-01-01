extends "res://tests/smoke_stairs.gd"
## Exercise the same player and failure thresholds as the full stair test, including both sides of each flight.

const LENGTH := 40.0
var routes := 0

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	await _wait(5)
	for id in [&"split_fork_up", &"split_merge_up", &"split_fork_down", &"split_merge_down"]:
		var room := (load(ChunkLibrary.scene_path(id)) as PackedScene).instantiate() as ChunkBase
		if room == null:
			get_tree().quit(1)
			return
		room.build_static()
		for problem in room.validate_geometry():
			fails.append("%s: %s" % [id, problem])
		if room.bounds.size.z != LENGTH:
			fails.append("%s: expected a 40 m split" % id)
		for socket: ConnectorDef in room._ext:
			if socket.pos.z != -LENGTH:
				fails.append("%s: exit not aligned with the extended wall" % id)
		add_child(room)
		await _wait(2)
		_check_service(id, room)
		for i in room.stair_runs.size():
			var flight: Dictionary = room.stair_runs[i]
			var side: Vector3 = (flight.b - flight.a).cross(Vector3.UP).normalized()
			var side_room := minf(0.75, float(flight.width) * 0.5 - 0.4)
			for offset in [0.0, -side_room, side_room]:
				var lane := flight.duplicate()
				lane.a += side * offset
				lane.b += side * offset
				for down in [false, true]:
					for sprint in [true, false]:
						await _walk("%s lane%+.2f" % [id, offset], i, lane, down, sprint)
		var upper := String(id).ends_with("up")
		var z := 33.0 - LENGTH if String(id).begins_with("split_merge") else -33.0
		var cross_route := {"a": Vector3(-11.8, 6, z), "b": Vector3(6, 6, z), "width": 2.0}
		if not upper:
			cross_route = {"a": Vector3(-4, 0, z), "b": Vector3(5, 0, z), "width": 2.0}
		for sprint in [false, true]:
			for reverse in [false, true]:
				await _walk("%s service walk" % id, room.stair_runs.size(), cross_route, reverse, sprint)
			await _route(id, "ground", [Vector3(-5, 0, 4.5), Vector3(-9, 0, 8.5), Vector3(-9, 0, 27.8)], sprint)
			if upper:
				await _route(id, "switch up", [Vector3(-5, 0, 4.5), Vector3(-9, 0, 8.5), Vector3(-9, 0, 27.8),
					Vector3(-9, 0, 36.2), Vector3(7, 0, 36.2), Vector3(8.5, 0, 37.94), Vector3(12.96, 0, 37.94),
					Vector3(12.96, 6, 27.12), Vector3(9, 6, 27.12)], sprint)
				await _route(id, "gallery", [Vector3(4, 0, 8.5), Vector3(12.5, 3, 8.5), Vector3(12.5, 6, 18), Vector3(9, 6, 21.5), Vector3(9, 6, 27.8)], sprint)
				await _route(id, "catwalk", [Vector3(-12.5, 0, 1.6), Vector3(-12.5, 6, 21), Vector3(9, 6, 21), Vector3(9, 6, 27.8)], sprint)
			else:
				await _route(id, "switch down", [Vector3(-5, 0, 4.5), Vector3(-9, 0, 8.5), Vector3(-9, 0, 30.5),
					Vector3(-6.25, 0, 30.5), Vector3(4, -5, 30.5), Vector3(9, -5, 30.5)], sprint)
				await _route(id, "basement", [Vector3(10.9, 0, 4.5), Vector3(10.9, -5, 16), Vector3(9, -5, 17.5), Vector3(9, -5, 27.8)], sprint)
		room.free()
	_release()
	for failure in fails:
		printerr("FAIL " + failure)
	print("Split: %d failures in %d walks and %d routes" % [fails.size(), runs, routes])
	player.free()
	get_node("/root/AudioDirector").quit_game(0 if fails.is_empty() and runs == 232 and routes == 28 else 1)

func _check_service(id: StringName, room: ChunkBase) -> void:
	var lower := String(id).ends_with("down")
	var merge := String(id).begins_with("split_merge")
	var u := 27.36 if lower else 28.87
	var drain := Vector3(9 if lower else -9, -5 if lower else 0, u - LENGTH if merge else -u)
	var ray := PhysicsRayQueryParameters3D.create(drain + Vector3.UP * 0.4, drain + Vector3.DOWN * 0.4, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit.position.y - drain.y + 0.15) > 0.035:
		fails.append("%s: service channel is missing or covered by flat collision" % id)
	if not lower:
		return
	# The dressed room replaces the deck cabinet with a feed-water tank.
	# Require usable cover on both ends, with clearance for a standing player.
	for u_end in [2.08, 10.32]:
		var expected := Vector3(-12.7, 0.05, u_end - LENGTH if merge else -u_end)
		var present := false
		for p: Vector3 in room._covers:
			if p.distance_to(expected) < 0.04:
				present = true
		if not present:
			fails.append("%s: missing tank cover at %s" % [id, expected])
		var shape := PhysicsShapeQueryParameters3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		shape.shape = capsule
		shape.collision_mask = 1
		shape.exclude = [player.get_rid()]
		shape.transform = Transform3D(Basis.IDENTITY, expected + Vector3.UP * 0.9)
		if not get_world_3d().direct_space_state.intersect_shape(shape).is_empty():
			fails.append("%s: tank cover blocked at %s" % [id, expected])

## Follow each branch without teleporting between flights. Positive z is distance from the single door.
func _route(id: StringName, branch: String, path: Array[Vector3], sprint: bool) -> void:
	routes += 1
	_release()
	# Retain the old branch checkpoint, then walk the new twelve metres to the door.
	var endpoint: Vector3 = path.back()
	endpoint.z = LENGTH - 0.2
	path.append(endpoint)
	path.push_front(Vector3(0, 0, 1.6 if branch == "catwalk" else 4.5))
	path.push_front(Vector3(0, 0, 0.2))
	var merge := String(id).begins_with("split_merge")
	if merge:
		path.reverse()
	for i in path.size():
		path[i].z = path[i].z - LENGTH if merge else -path[i].z
	player.global_position = path.pop_front() + Vector3.UP * 0.15
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _wait(10)
	Input.action_press("move_forward")
	if sprint:
		Input.action_press("sprint")
	for point in path:
		var ticks := 0
		while point.distance_to(player.global_position) > 0.4:
			var d := point - player.global_position
			player.camera_rig.yaw = atan2(-d.x, -d.z)
			await get_tree().physics_frame
			ticks += 1
			if ticks > 8 * Engine.physics_ticks_per_second:
				fails.append("%s %s sprint=%s: missed %s at %s" % [id, branch, sprint, point, player.global_position])
				_release()
				return
	_release()
