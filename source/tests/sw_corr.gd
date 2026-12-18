extends "res://tests/smoke_stairs.gd"
## Combined player, navigation and line-of-sight checks for the interior rooms.
const ROOMS := [&"corridor_straight", &"lab_corridor", &"service_tunnel", &"shaft_up", &"shaft_top"]
const VISUAL := 1 << 26

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = preload("res://game/player/player.tscn").instantiate() as Player
	add_child(player)
	for id in ROOMS:
		var room := (load(ChunkLibrary.scene_path(id)) as PackedScene).instantiate() as ChunkBase
		room.build_static()
		var meta := room.meta()
		var def := room.make_def(id, meta.biome, meta.weight, meta.tags)
		fails.append_array(preload("res://tests/test_level_routes.gd").check_def(def))
		for issue in room.validate_geometry():
			fails.append("%s: %s" % [id, issue])
		if not room.skipped_kits.is_empty():
			fails.append("%s: dropped props %s" % [id, room.skipped_kits])
		add_child(room)
		room.build_dynamic()
		await _check_view(room, def)
		var paths := room.stair_runs.duplicate()
		if id == &"service_tunnel":
			for z in [[-1.0, -3.5], [-11.5, -8.0]]:
				paths.append({"a": Vector3(1.1, 0, z[0]), "b": Vector3(1.1, 1.6, z[1]), "width": 1.6})
			paths.append({"a": Vector3(1.1, 1.6, -4.7), "b": Vector3(1.1, 1.6, -6.8), "width": 1.6})
		if def.has_tag("lane"):
			paths.append({"a": Vector3(0, 0, -1.4), "b": Vector3(0, 0, -10.6), "width": 1.0})
		for i in paths.size():
			for down in [false, true]:
				for sprint in [true, false]:
					await _walk(String(id), i, paths[i], down, sprint)
		room.free()
	_release()
	for msg in fails:
		printerr("FAIL ", msg)
	print("CORRIDORS: %d walks, %d failures" % [runs, fails.size()])
	AudioDirector.quit_game(0 if fails.is_empty() and runs == 48 else 1)

## Include visual-only wall trim. Physics rays alone miss fake panels across an open door.
func _check_view(room: ChunkBase, def: ChunkDef) -> void:
	var probe := StaticBody3D.new()
	probe.collision_layer = VISUAL
	probe.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = (room.get_node("Mesh") as MeshInstance3D).mesh.create_trimesh_shape()
	probe.add_child(shape)
	room.add_child(probe)
	await _wait(3)
	for door: ConnectorDef in def.entries + def.exits:
		for y: float in [0.55, 1.7, 3.0]:
			var p: Vector3 = door.pos + Vector3.UP * y
			_clear(def.id, p + door.facing * 0.1, p - door.facing * 0.85)
	if def.has_tag("lane"):
		_clear(def.id, Vector3(0, 1.7, -0.85), Vector3(0, 1.7, -11.15))
	if def.id == &"lab_corridor":
		var panes := 0
		for node in get_tree().get_nodes_in_group(&"glass"):
			if node is BreakableGlass and room.is_ancestor_of(node) and absf(node.normal().z) > 0.3:
				panes += 1
		if panes != 2:
			fails.append("Lab needs two angled, breakable panes")
	probe.free()

func _clear(id: StringName, a: Vector3, b: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(a, b, VISUAL | 1, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		fails.append("%s: blocked opening at %s" % [id, hit.position])
