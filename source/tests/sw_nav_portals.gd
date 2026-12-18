extends Node3D
## Exercise both directions of unique connections from bounded generated runs.
var failures := 0

func _ready() -> void:
	var seen := {}
	var cases: Array = []
	for seed_id in [1234, 42, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9]:
		var gen := ChunkGenerator.new(seed_id)
		if not gen.ensure_depth(24):
			printerr("No depth 24 for seed ", seed_id)
			failures += 1
		for edge in gen.edges:
			var a: ChunkGenerator.Placed = gen.placed[edge.a]
			var b: ChunkGenerator.Placed = gen.placed[edge.b]
			var key := "%s/%d to %s/%d" % [a.def.id, edge.a_exit, b.def.id, edge.b_entry]
			if seen.has(key):
				continue
			seen[key] = true
			var map := NavigationServer3D.map_create()
			NavigationServer3D.map_set_use_async_iterations(map, false)
			NavigationServer3D.map_set_active(map, true)
			NavigationServer3D.map_set_edge_connection_margin(map, 1.5)
			var regions := []
			for p in [a, b]:
				ChunkLibrary.bake_nav(p.def)
				var region := NavigationServer3D.region_create()
				NavigationServer3D.region_set_map(region, map)
				NavigationServer3D.region_set_navigation_mesh(region, p.def.nav_mesh)
				NavigationServer3D.region_set_transform(region, p.xform())
				regions.append(region)
			var door := a.exit_world(edge.a_exit)
			cases.append([key, map, regions, door.pos, door.facing])
	for i in 4:
		await get_tree().physics_frame
	for c in cases:
		_check(c[0], c[1], c[2], c[3], c[4])
		for r in c[2]:
			NavigationServer3D.free_rid(r)
		NavigationServer3D.free_rid(c[1])
	print("NAV PORTALS: %d failures in %d directions" % [failures, cases.size()*2])
	AudioDirector.quit_game(1 if failures or cases.is_empty() else 0)

func _check(key: String, map: RID, regions: Array, pos: Vector3, dir: Vector3) -> void:
	NavigationServer3D.map_force_update(map)
	var a := NavigationServer3D.region_get_closest_point(regions[0], pos - dir * 2.5)
	var b := NavigationServer3D.region_get_closest_point(regions[1], pos + dir * 2.5)
	for route in [[a,b], [b,a]]:
		var path := NavigationServer3D.map_get_path(map, route[0], route[1], true)
		if path.size() < 2 or path[-1].distance_to(route[1]) > 0.8:
			failures += 1
			printerr("FAIL ", key, " ", pos, " ", route, " stops ", path[-1] if path.size() else "empty")
