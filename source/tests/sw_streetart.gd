extends "res://tests/smoke_stairs.gd"
## Verify the actual relief, then cross the raised surfaces with the player controller.
## Headless with --fixed-fps 120. The line-of-sight and roof runs stay in sw_sky_routes and sw_dock.

var probes := 0

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	for id: String in ["street_segment", "street_gate", "loading_dock"]:
		var room := (load("res://game/world/chunks/%s.tscn" % id) as PackedScene).instantiate() as ChunkBase
		room.build_static()
		for issue in room.validate_geometry():
			fails.append("%s %s" % [id, issue])
		if not room.skipped_kits.is_empty():
			fails.append("%s dropped props %s" % [id, room.skipped_kits])
		for point in room._slots:
			if not room._marker_ok(point.pos):
				fails.append("%s obstructed spawn %s" % [id, point.pos])
		add_child(room)
		await _wait(3)
		var end := room.bounds.position.z
		_probe(id, Vector3(0, 0, -0.1))
		_probe(id, Vector3(0, 0, end + 0.1))
		if id == "loading_dock":
			for p in [Vector3(9.4, 4.35, -7.1), Vector3(3, 0.42, -6.25), Vector3(3, 0.21, -2.7),
					Vector3(3, 0.21, -10.0), Vector3(0, 0, -26.7), Vector3(0, 0.11, -29.7),
					Vector3(0, 0.22, -35), Vector3(0, 0.11, -40.3), Vector3(7.08, 0.18, -25.45)]:
				_probe(id, p)
			await _cross(id + " sorting aisle", Vector3(3, 0.42, -2.35), Vector3(3, 0.42, -10.15))
			await _cross(id + " scale", Vector3(0, 0, -28), Vector3(0, 0, -40.4))
		else:
			for side in [-1, 1]:
				_probe(id, Vector3(side * 4.78, -0.06, -14))
				_probe(id, Vector3(side * 5.18, 0.075, -15.05))
			_probe(id, Vector3(-6.02, 0.127, -15))
			var doors: Array = [-8.0, -34.0] if id == "street_segment" else [-9.5]
			for z: float in doors:
				_probe(id, Vector3(-4.55, 0.075, z))
				_probe(id, Vector3(-8.9, 0.046 if id == "street_segment" else 0.15, z))
				_probe(id, Vector3(-9.96, 0 if id == "street_segment" else 0.15, z))
				if id == "street_segment":
					_probe(id, Vector3(-11, 0, z))
					_probe(id, Vector3(-13.45, 0, z))
					await _cross(id + " shop", Vector3(-6.1, 0.15, z), Vector3(-13.1, 0, z))
				else:
					await _walk(id, runs, {"a": Vector3(-6.1, 0.15, z), "b": Vector3(-9.85, 0.15, z), "width": 2.0}, false, true)
		_release()
		room.free()
	player.queue_free()
	await _wait(2)
	for issue in fails:
		printerr("SW_STREETART ", issue)
	var ok := fails.is_empty() and runs == 17 and probes == 38
	print("SW_STREETART ", "PASS" if ok else "FAIL", " walks=", runs, " heights=", probes, " issues=", fails.size())
	AudioDirector.quit_game(0 if ok else 1)

func _probe(id: String, p: Vector3) -> void:
	probes += 1
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.32, p + Vector3.DOWN * 0.35, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit.position.y - p.y) > 0.012:
		fails.append("%s expected surface %s, got %s" % [id, p, hit.get("position", "missing")])

func _cross(id: String, a: Vector3, b: Vector3) -> void:
	for down in [false, true]:
		for sprint in [false, true]:
			await _walk(id, runs, {"a": a, "b": b, "width": 1.15}, down, sprint)
