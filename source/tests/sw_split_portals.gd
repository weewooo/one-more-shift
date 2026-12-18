extends "res://tests/sw_nav_portals.gd"
## Pin both directions of every split-to-lane transition even when the generated seeds change.
const LANES := [&"lab_corridor", &"corridor_straight", &"service_tunnel", &"skybridge", &"underpass"]
const ROOMS := [&"split_fork_down", &"split_fork_up", &"split_merge_down", &"split_merge_up"]
const REPRO := {
	"split_fork_down/0": Vector3(-14, -4, -728),
	"split_fork_up/0": Vector3(-4, 11, -344),
	"split_fork_down/1": Vector3(14, 0, -286)
}

func _ready() -> void:
	ChunkMats.warm()
	var cases := []
	for id in ROOMS:
		var room := ChunkLibrary.get_def(id)
		var fork := room.is_fork()
		for side in 2:
			var socket := (room.exits[side] if fork else room.entries[side]) as ConnectorDef
			var key := "%s/%d" % [id, side]
			var pos: Vector3 = REPRO.get(key, Vector3.ZERO)
			for lane_id in LANES:
				var lane := ChunkLibrary.get_def(lane_id)
				var mate := (lane.entries[0] if fork else lane.exits[0]) as ConnectorDef
				for q in 4:
					var nav := NavigationServer3D.map_create()
					NavigationServer3D.map_set_use_async_iterations(nav, false)
					NavigationServer3D.map_set_active(nav, true)
					NavigationServer3D.map_set_edge_connection_margin(nav, 1.5)
					var regions := [_region(nav, room, socket, pos, q), _region(nav, lane, mate, pos, q)]
					cases.append(["%s %s q%d" % [key, lane_id, q], nav, regions, pos, GenMath.rot(socket.facing, q)])
	for i in 4:
		await get_tree().physics_frame
	for c in cases:
		_check(c[0], c[1], c[2], c[3], c[4])
		for region in c[2]:
			NavigationServer3D.free_rid(region)
		NavigationServer3D.free_rid(c[1])
	print("SPLIT PORTALS: %d failures in %d directions" % [failures, cases.size() * 2])
	AudioDirector.quit_game(int(failures > 0 or cases.size() != 160))

func _region(nav: RID, room: ChunkDef, socket: ConnectorDef, pos: Vector3, q: int) -> RID:
	ChunkLibrary.bake_nav(room)
	var rid := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(rid, nav)
	NavigationServer3D.region_set_navigation_mesh(rid, room.nav_mesh)
	NavigationServer3D.region_set_transform(rid, GenMath.xform(pos - GenMath.rot(socket.pos, q), q))
	if q == 0 and OS.get_cmdline_user_args().has("--trace-portals"):
		var points := PackedVector3Array()
		for vertex in room.nav_mesh.get_vertices():
			var local := vertex - socket.pos
			if absf(local.z) < 1.8 and absf(local.y) < 1 and absf(local.x) < 2:
				points.append(local)
		print(room.id, " ", socket.pos, " ", points)
	return rid
