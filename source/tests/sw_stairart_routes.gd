extends "res://tests/smoke_stairs.gd"
## Verify the lateral routes in addition to the full suite's longitudinal stair walks.

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	await _wait(5)
	for id in ["stairwell_up", "stairwell_down", "corridor_elbow_l", "corridor_elbow_r"]:
		var chunk := (load("res://game/world/chunks/%s.tscn" % id) as PackedScene).instantiate() as ChunkBase
		chunk.build_static()
		add_child(chunk)
		await _wait(3)
		for issue in chunk.validate_geometry():
			fails.append("%s %s" % [id, issue])
		_check_lamps(chunk)
		if id.begins_with("stairwell"):
			var y := 3.6 if chunk.variant == "up" else -3.6
			for z in [-10.65, -11.0, -11.35]:
				var route := {"a": Vector3(-1.5, y, z), "b": Vector3(2.4, y, z), "width": 1.2}
				for reverse in [false, true]:
					await _walk(id + " landing", 0, route, reverse, false)
		else:
			var side := 1.0 if chunk.variant == "r" else -1.0
			await _walk(id, 0, {"a": Vector3(0, 0, -1.5), "b": Vector3(0, 0, -7.5), "width": 2.0}, false, true)
			await _walk(id, 1, {"a": Vector3(side * 1.2, 0, -7.5), "b": Vector3(side * 11.6, 0, -7.5), "width": 2.0}, false, true)
		chunk.free()
	_release()
	await _check_elbow_seam()
	for msg in fails:
		printerr("FAIL ", msg)
	print("SW-STAIRART %d walks, %d failures" % [runs, fails.size()])
	player.queue_free()
	await _wait(2)
	AudioDirector.quit_game(0 if fails.is_empty() else 1)

## Preserve the exact old turn even if no sampled generator seed chooses it.
func _check_elbow_seam() -> void:
	var gen := ChunkGenerator.new(0)
	var elbow_def := ChunkLibrary.get_def(&"corridor_elbow_r")
	var stair_def := ChunkLibrary.get_def(&"stairwell_down")
	if elbow_def == null or stair_def == null or elbow_def.entries.is_empty() or stair_def.entries.is_empty():
		fails.append("Missing elbow or stair entry")
		return
	var socket := {"pos": Vector3(0, 12, -256), "facing": Vector3.FORWARD, "type": ConnectorDef.DOOR}
	var elbow := gen._place(elbow_def, 0, socket, [0], "")
	if elbow == null or elbow.def.exits.is_empty():
		fails.append("Could not place the right elbow")
		return
	var door := elbow.exit_world(0)
	var stair := gen._place(stair_def, 0, door, [elbow.id], "")
	var seam := Vector3(12, 12, -263.5)
	if stair == null or door.pos != seam or door.facing != Vector3.RIGHT or stair.entry_world(0).pos != seam:
		fails.append("Elbow and descending stair no longer join at %s" % seam)
		return

	var nav := NavigationServer3D.map_create()
	NavigationServer3D.map_set_use_async_iterations(nav, false)
	NavigationServer3D.map_set_active(nav, true)
	NavigationServer3D.map_set_edge_connection_margin(nav, 1.5)
	var regions: Array[RID] = []
	for room: ChunkGenerator.Placed in [elbow, stair]:
		ChunkLibrary.bake_nav(room.def)
		var region := NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(region, nav)
		NavigationServer3D.region_set_navigation_mesh(region, room.def.nav_mesh)
		NavigationServer3D.region_set_transform(region, room.xform())
		regions.append(region)
	await _wait(4)
	NavigationServer3D.map_force_update(nav)
	var a := NavigationServer3D.region_get_closest_point(regions[0], seam + Vector3.LEFT * 2.5)
	var b := NavigationServer3D.region_get_closest_point(regions[1], seam + Vector3.RIGHT * 2.5)
	var reached := 0
	for arc in [[a, b], [b, a]]:
		var path := NavigationServer3D.map_get_path(nav, arc[0], arc[1], true)
		if path.size() < 2 or path[0].distance_to(arc[0]) > 0.8 or path[-1].distance_to(arc[1]) > 0.8:
			fails.append("Elbow/stair navigation %s -> %s broke at %s" % [arc[0], arc[1], path[-1] if path.size() else "empty"])
		else:
			reached += 1
	for region in regions:
		NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(nav)
	print("SW-STAIRART elbow/stair portal %d/2 directions at %s" % [reached, seam])

func _check_lamps(chunk: ChunkBase) -> void:
	var mesh := (chunk.get_node("Mesh") as MeshInstance3D).mesh
	var emitters := PackedVector3Array()
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) in [ChunkMats.get_mat(&"lamp_warm"), ChunkMats.get_mat(&"lamp_cool"), ChunkMats.get_mat(&"lamp_cool_dim")]:
			emitters.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	for spec in chunk._dyn_specs:
		if spec.kind == &"light":
			var nearest := INF
			for v in emitters:
				nearest = minf(nearest, v.distance_to(spec.pos))
			if nearest > 1.3:
				fails.append("%s light at %s is %.2f m from visible fixtures" % [chunk.chunk_id, spec.pos, nearest])
