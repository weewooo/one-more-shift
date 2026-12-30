extends SceneTree
## Check the actual warehouse meshes and layer-1 shot collision along the same sightlines.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	# Neither preload nor the class name: the autoloads do not exist yet when this script compiles, and both would compile the rooms with it.
	load("res://game/world/chunks/chunk_mats.gd").warm()
	var hall: Node3D = load("res://game/world/chunks/warehouse_hall.tscn").instantiate()
	hall.build_static()
	root.add_child(hall)
	await physics_frame
	await physics_frame
	var space := hall.get_world_3d().direct_space_state
	var meshes := hall.find_children("*", "MeshInstance3D", true, false)
	# The west dispatch approach is clear. The first west rack starts one bay later.
	# Each row gives the side, Z and occupancy from floor to top. Aim through
	# the loads, 25 cm off the narrow packing seam between cartons or drums.
	var rows := [
		[-1, -9.85, [false, false, false, false]],
		[-1, -12.85 + 0.25, [true, true, false, true]],
		[1, -11.15 + 0.25, [true, true, true, false]],
	]
	var failures := 0
	var heights := [0.6, 1.54, 2.0, 3.6]
	for row in rows:
		for i in heights.size():
			var origin := Vector3(row[0] * 4, heights[i], row[1])
			var end: Vector3 = origin + Vector3.RIGHT * row[0] * 3
			var ray := PhysicsRayQueryParameters3D.create(origin, end, 1)
			var solid := not space.intersect_ray(ray).is_empty()
			var visible := _hits_mesh(meshes, origin, end)
			if visible != row[2][i] or solid != visible:
				printerr("Rack mismatch at ", origin, " expected ", row[2][i], " mesh ", visible, " physics ", solid)
				failures += 1
	if failures == 0:
		print("RACK PASSED (12 paired mesh and physics rays)")
	quit(int(failures > 0))

func _hits_mesh(meshes: Array[Node], from: Vector3, to: Vector3) -> bool:
	for item: MeshInstance3D in meshes:
		if not item.is_visible_in_tree() or not item.mesh:
			continue
		var a := item.to_local(from)
		var b := item.to_local(to)
		if item.get_aabb().intersects_segment(a, b) == null:
			continue
		var faces := item.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			if Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2]) != null:
				return true
	return false
