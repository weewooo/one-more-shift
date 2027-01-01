extends "res://tests/smoke_stairs.gd"
## Walk all stairs and ramps, both extensions and their flanking paths with the real player controller.

var sightlines := 0

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	await _wait(5)
	for id in ["loading_dock", "garage_deck", "garage_climb"]:
		var room := (load(ChunkLibrary.scene_path(StringName(id))) as PackedScene).instantiate() as ChunkBase
		room.build_static()
		add_child(room)
		await _wait(2)
		for issue in room.validate_geometry():
			fails.append("%s: %s" % [id, issue])
		if not room.skipped_kits.is_empty():
			fails.append("%s: dropped props %s" % [id, room.skipped_kits])
		if id != "loading_dock":
			_check_vans(room, id)
		var routes := room.stair_runs.duplicate()
		var length_m := 42.0 if id == "loading_dock" else 54.0
		var exit_pos := Vector3(0, 6 if id == "garage_climb" else 0, -length_m)
		var info := room.meta()
		var layout := room.make_def(StringName(id), info.biome, info.weight, info.tags)
		if room.bounds.size.z != length_m or layout.exits.size() != 1 or layout.exits[0].pos != exit_pos:
			fails.append("%s: wrong exit or room length" % id)
		var extension_z := -28.0 if id == "loading_dock" else -42.0
		var slots := 0
		for point in layout.spawn_slots:
			if point.pos.z < extension_z:
				slots += 1
				if not room._marker_ok(point.pos):
					fails.append("%s: obstructed spawn at %s" % [id, point.pos])
		var has_cover := false
		for point in layout.cover_points:
			if point.z < extension_z:
				has_cover = true
		if slots < 3 or not has_cover:
			fails.append("%s: missing spawns or cover in new section" % id)
		var goal := exit_pos + Vector3.BACK * 1.5
		var through := -26.0 if id == "garage_climb" else -length_m + 2.5
		for x in [-0.8, 0.0, 0.8]:
			var eye := Vector3(x, 1.65, 0)
			var ray := PhysicsRayQueryParameters3D.create(eye + Vector3.FORWARD, eye + goal, 1)
			if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				fails.append("%s: blocked exit view at x=%s" % [id, x])
			sightlines += 1
			routes.append({"a": Vector3(x, 0, -2.5), "b": Vector3(x, 0, through), "width": 1.1})
			if id == "garage_climb":
				routes.append({"a": Vector3(x, 6, -40.7), "b": Vector3(x, 6, -51.5), "width": 1.1})
		if id == "loading_dock":
			for x in [-3.5, 1.8, -14.1]:
				routes.append({"a": Vector3(x, 0, -30.0), "b": Vector3(x, 0, -39.3), "width": 1.1})
			var kiosk := Vector3(9.2, 0, -35)
			var reach := Vector3.FORWARD.rotated(Vector3.UP, -PI / 8.0) * 3.0
			routes.append({"a": kiosk - reach, "b": kiosk + reach, "width": 1.4})
			for x in [-8.0, 8.0]:
				routes.append({"a": Vector3(x, 0, -8.25), "b": Vector3(x, 0, -14.6), "width": 1.1})
		else:
			for x in [-11.0, 5.9]:
				routes.append({"a": Vector3(x, goal.y, -43.8), "b": Vector3(x, goal.y, -51.3), "width": 1.1})
			routes.append({"a": Vector3(-3.76, 0, -15.45), "b": Vector3(-9.42, 1.3, -16.35), "width": 2.1})
			routes.append({"a": Vector3(-11, 0, -6), "b": Vector3(-11, -3, -17.5), "width": 2.0})
			routes.append({"a": Vector3(8.35, 0, -6), "b": Vector3(8.35, 3, -17.5), "width": 2.0})
			routes.append({"a": Vector3(9.8, 3, -27.5), "b": Vector3(9.8, goal.y, -39), "width": 2.0})
			if id == "garage_deck":
				routes.append({"a": Vector3(-9.5, -3, -27.5), "b": Vector3(-9.5, 0, -39), "width": 2.0})
		var start := runs
		for i in routes.size():
			var offsets := [0.0, -0.55, 0.55] if i < room.stair_runs.size() else [0.0]
			for offset in offsets:
				var lane: Dictionary = routes[i].duplicate()
				var delta: Vector3 = lane.b - lane.a
				var shift: Vector3 = delta.cross(Vector3.UP).normalized() * offset
				lane.a += shift
				lane.b += shift
				for down in [false, true]:
					for sprint in [true, false]:
						await _walk("%s offset %s" % [id, offset], i, lane, down, sprint)
		print("%s: %d walks" % [id, runs - start])
		room.queue_free()
		await get_tree().process_frame
	_release()
	player.queue_free()
	await _wait(2)
	for issue in fails:
		printerr("FAIL " + issue)
	print("DOCK GARAGE: %d walks, %d sightlines, %d issues" % [runs, sightlines, fails.size()])
	AudioDirector.quit_game(0 if fails.is_empty() and runs == 196 and sightlines == 9 else 1)

func _check_vans(room: ChunkBase, id: String) -> void:
	var count := 0
	var styles := {}
	for child in room.get_children():
		var shell := child.get_node_or_null("Shell") as MeshInstance3D
		if not shell:
			continue
		count += 1
		var slide := child.get_node_or_null("SlidingDoor") as MeshInstance3D
		if not slide or not shell.get_surface_override_material(0) or not slide.get_surface_override_material(0):
			fails.append("%s: vehicle lacks sliding door or shared paint" % id)
			continue
		var bounds := shell.mesh.get_aabb()
		if absf(bounds.position.y) > 0.01 or absf(bounds.size.z - 4.4) > 0.04:
			fails.append("%s: vehicle lost its tyre contact or length" % id)
		var style := "Freight"
		for name_ in ["Crew", "Service", "Refrigeration"]:
			if child.has_node(name_):
				style = name_
		styles[style] = true
		if (slide.position.z < -0.65) != (style == "Service") or child.has_node("ToolBay") != (style == "Service"):
			fails.append("%s: door position does not match service kit" % id)
	if count != (11 if id == "garage_climb" else 12) or styles.size() != 4:
		fails.append("%s: unexpected imported van count in four configurations, got %d in %d" % [id, count, styles.size()])
