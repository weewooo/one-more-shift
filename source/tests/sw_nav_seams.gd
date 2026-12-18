extends Node3D
## A fallback through the other branch can hide a missing seam. Check local path length, too.
const LANES := [&"skybridge", &"underpass", &"service_tunnel", &"lab_corridor", &"corridor_straight"]
var checks := 0
var failures := 0

func _ready() -> void:
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_edge_connection_margin(map, 1.5)
	# Preserve the original seed 1234 fork while respecting edited door positions and lengths.
	var fork := ChunkLibrary.get_def(&"split_fork_down")
	var merge := ChunkLibrary.get_def(&"split_merge_down")
	var origin := Vector3(0, 6, -206)
	_region(fork, origin)
	var doors: Array[Vector3] = []
	var merge_origin := Vector3.ZERO
	for side in 2:
		var join := origin + (fork.exits[side] as ConnectorDef).pos
		doors.append(join)
		for id in [&"skybridge" if side == 0 else &"underpass", &"service_tunnel", &"lab_corridor"]:
			var lane := ChunkLibrary.get_def(id)
			var base := join - (lane.entries[0] as ConnectorDef).pos
			_region(lane, base)
			join = base + (lane.exits[0] as ConnectorDef).pos
			doors.append(join)
		var target := join - (merge.entries[side] as ConnectorDef).pos
		if side == 0:
			merge_origin = target
		elif not merge_origin.is_equal_approx(target):
			printerr("Lane exits do not align with the merge")
			failures += 1
	_region(merge, merge_origin)
	# Put isolated lane pairs in separate columns, away from the live fork.
	for a in LANES:
		for b in LANES:
			var seam := Vector3((doors.size() + 1) * 12.0, 0, 0)
			doors.append(seam)
			var first := ChunkLibrary.get_def(a)
			var second := ChunkLibrary.get_def(b)
			_region(first, seam - (first.exits[0] as ConnectorDef).pos)
			_region(second, seam - (second.entries[0] as ConnectorDef).pos)
	for i in 4:
		await get_tree().physics_frame
	NavigationServer3D.map_force_update(map)
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		printerr("No active navigation map")
		AudioDirector.quit_game(1)
		return
	for door in doors:
		_query(door - Vector3.FORWARD * 2.5, door + Vector3.FORWARD * 2.5)
		_query(door + Vector3.FORWARD * 2.5, door - Vector3.FORWARD * 2.5)
	for d in [-0.05, 0.0, 0.05, 0.5]:
		_query(doors[0] + Vector3(0.7, 0, -d), doors[1] + Vector3.FORWARD * 2.0, d == 0.0)
	print("SEAM NAVIGATION: %d failures in %d queries" % [failures, checks])
	AudioDirector.quit_game(1 if failures or checks < 70 else 0)

func _region(def: ChunkDef, pos: Vector3) -> void:
	ChunkLibrary.bake_nav(def)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = def.nav_mesh
	region.position = pos
	add_child(region)

func _query(start: Vector3, goal: Vector3, bridge := false) -> void:
	checks += 1
	var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, start, goal, true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	if bridge:
		print("Seed 1234 bridge route length: %.2f m" % length)
	if path.size() < 2 or path[0].distance_to(start) > 1.0 or path[-1].distance_to(goal) > 1.0 or length > start.distance_to(goal) * 2.0:
		failures += 1
		printerr("NAV FAIL ", start, " to ", goal, " length ", length)
