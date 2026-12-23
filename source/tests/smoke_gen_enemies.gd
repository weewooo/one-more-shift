extends Node
## Chunk navigation + encounter smoke (headless): navmesh paths cross chunk seams (door, street, rooftop, vertical connectors),
## enemies spawn ahead of the player only (never within 16 m / in view), stay within the budget, and vanish with unloaded chunks.
## godot --headless --path . res://tests/smoke_gen_enemies.tscn

var fails: Array = []
var world: Node3D
var st: ChunkStreamer
var player: Player
var route: Array = []
var seg := 0
var seg_t := 0.0
var moving := false
var max_alive := 0

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	world = (load("res://game/world/gen/endless_rooms.tscn") as PackedScene).instantiate() as Node3D
	world.seed_override = 4242
	world.enemies = true
	add_child(world)
	st = world.streamer
	player = world.player as Player
	player.health.auto_restart = false
	await _frames(5)
	await _internal_paths()
	await _seam_pairs()
	# 1) seam paths: every edge among live chunks (all connector types appear across seeds; this seed covers doors)
	await _seam_paths(st)
	# other seeds exercise rooftop/vertical seams
	for s in [11, 12, 13, 14, 15, 16]:
		st.regenerate(s)
		await _frames(6)
		await _seam_paths(st)
	st.regenerate(4242)
	await _frames(6)
	# 2) walk the spine; enemies arm ahead
	st.gen.ensure_depth(30)
	var idx := 0
	var spine: Array = [0]
	while spine.size() < 14:
		var nxt := -1
		for e in st.gen.edges:
			if e["a"] == idx:
				nxt = e["b"]
				break
		if nxt < 0:
			break
		spine.append(nxt)
		idx = nxt
	for ix in spine:
		var p := st.gen.placed[ix] as ChunkGenerator.Placed
		if ix != 0:
			route.append(p.entry_world(0)["pos"] + Vector3(0, 0.15, 0) - st.offset)
		route.append(p.exit_world(0)["pos"] + Vector3(0, 0.15, 0) - st.offset - p.exit_world(0)["facing"] * 0.5)
	player.global_position = route[0]
	moving = true
	var guard := 0
	while moving and guard < 5000:
		await get_tree().physics_frame
		guard += 1
	await _frames(60)
	var enc: ChunkEncounters = world.encounters
	print("encounters: spawned %d, max alive %d, min spawn dist %.1f, armed now %d" % [enc.total_spawned, max_alive, enc.min_spawn_dist, enc.armed.size()])
	_check(enc.total_spawned >= 8, "too few enemies spawned: %d" % enc.total_spawned)
	_check(max_alive <= enc.budget, "budget exceeded: %d" % max_alive)
	_check(enc.min_spawn_dist >= ChunkEncounters.MIN_DIST - 0.5, "enemy spawned within %.1f m of the player" % enc.min_spawn_dist)
	# 3) every living enemy belongs to a live chunk (others were freed with their chunk)
	var orphans := 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var ok := false
		for k in st.live:
			if (st.live[k] as Node).is_ancestor_of(e):
				ok = true
		if not ok:
			orphans += 1
	_check(orphans == 0, "%d enemies outlived their chunk" % orphans)
	# 4) regenerate clears every enemy
	st.regenerate(77)
	await _frames(10)
	_check(get_tree().get_nodes_in_group(&"enemy").is_empty(), "enemies left after regenerate: %d" % get_tree().get_nodes_in_group(&"enemy").size())
	_check(Engine.time_scale == 1.0, "Engine.time_scale changed")
	if fails.is_empty():
		print("SMOKE GEN ENEMIES PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE GEN ENEMIES FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

func _seam_paths(s: ChunkStreamer) -> void:
	var map := s.get_world_3d().navigation_map
	await _frames(20)
	NavigationServer3D.map_force_update(map)
	var tested := 0
	var kinds := {}
	for e in s.gen.edges:
		if not s.live.has(e["a"]) or not s.live.has(e["b"]):
			continue
		var a := s.gen.placed[e["a"]] as ChunkGenerator.Placed
		var b := s.gen.placed[e["b"]] as ChunkGenerator.Placed
		var x := a.exit_world(e["a_exit"])
		var f: Vector3 = x["facing"]
		var p0 := NavigationServer3D.map_get_closest_point(map, x["pos"] - s.offset - f * 5.0)
		var p1 := NavigationServer3D.map_get_closest_point(map, x["pos"] - s.offset + f * 5.0)
		var path := NavigationServer3D.map_get_path(map, p0, p1, true)
		tested += 1
		kinds[x["type"]] = true
		var ok := path.size() >= 2 and path[path.size() - 1].distance_to(p1) < 1.0
		_check(ok, "no nav path across %s seam %s -> %s (a %s, b %s)" % [x["type"], a.def.id, b.def.id, p0, p1])
	print("seam paths tested %d types %s" % [tested, kinds.keys()])

func _physics_process(dt: float) -> void:
	if world != null and world.encounters != null:
		max_alive = maxi(max_alive, world.encounters.alive_count())
	if not moving:
		return
	if seg >= route.size() - 1:
		moving = false
		return
	var a: Vector3 = route[seg]
	var b: Vector3 = route[seg + 1]
	seg_t += 6.0 * dt / maxf(a.distance_to(b), 0.01)
	if seg_t >= 1.0:
		seg += 1
		seg_t = 0.0
		return
	player.global_position = a.lerp(b, seg_t)
	player.velocity = Vector3.ZERO

## Regions are built on worker threads, so a busy machine needs more than a fixed number of frames. A map that stays empty
## still fails its path check afterwards.
func _synced(maps: Array) -> void:
	for i in 600:
		if maps.all(func(m: Array) -> bool: return NavigationServer3D.map_get_iteration_id(m[0]) > 0 and NavigationServer3D.map_get_closest_point_owner(m[0], Vector3.ZERO).is_valid()):
			return
		OS.delay_msec(5)
		await _frames(1)

## Every def's own navmesh: each entry reaches each exit (separate maps so no seam logic is involved).
func _internal_paths() -> void:
	ChunkLibrary.bake_all_nav()
	var maps: Array = []
	for d in ChunkLibrary.all():
		var map := NavigationServer3D.map_create()
		NavigationServer3D.map_set_active(map, true)
		NavigationServer3D.map_set_cell_size(map, 0.25)
		NavigationServer3D.map_set_cell_height(map, 0.25)
		var region := NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(region, map)
		NavigationServer3D.region_set_navigation_mesh(region, (d as ChunkDef).nav_mesh)
		maps.append([map, region, d])
	await _frames(20)
	await _synced(maps)
	for m in maps:
		var def := m[2] as ChunkDef
		for e in def.entries:
			for x in def.exits:
				var ec := e as ConnectorDef
				var xc := x as ConnectorDef
				var a := NavigationServer3D.map_get_closest_point(m[0], ec.pos - ec.facing * 1.5)
				var b := NavigationServer3D.map_get_closest_point(m[0], xc.pos - xc.facing * 1.5)
				var path := NavigationServer3D.map_get_path(m[0], a, b, true)
				_check(path.size() >= 2 and path[path.size() - 1].distance_to(b) < 1.0 and a.distance_to(ec.pos - ec.facing * 1.5) < 3.0, "%s: no nav path entry %s -> exit %s (a %s b %s)" % [def.id, ec.pos, xc.pos, a, b])
		NavigationServer3D.free_rid(m[1])
		NavigationServer3D.free_rid(m[0])

## Seams of every connector type on isolated two-chunk maps (layouts from many seeds, so rooftop/vertical/street edges occur).
func _seam_pairs() -> void:
	var want := {&"corridor_door": 3, &"street": 3, &"rooftop_gap": 3, &"vertical": 3}
	var cases: Array = []
	var seed_i := 1
	while seed_i < 400 and not want.is_empty():
		var g := ChunkGenerator.new(seed_i)
		g.generate_chunks(30)
		for e in g.edges:
			var a := g.placed[e["a"]] as ChunkGenerator.Placed
			var x := a.exit_world(e["a_exit"])
			if want.has(x["type"]):
				cases.append([g, e])
				want[x["type"]] -= 1
				if want[x["type"]] <= 0:
					want.erase(x["type"])
		seed_i += 1
	_check(want.is_empty(), "no layouts with connector types %s" % [want.keys()])
	var maps: Array = []
	for c in cases:
		var g := c[0] as ChunkGenerator
		var e: Dictionary = c[1]
		var map := NavigationServer3D.map_create()
		NavigationServer3D.map_set_active(map, true)
		NavigationServer3D.map_set_cell_size(map, 0.25)
		NavigationServer3D.map_set_cell_height(map, 0.25)
		NavigationServer3D.map_set_edge_connection_margin(map, 1.5)
		var rids: Array = []
		for k in [e["a"], e["b"]]:
			var p := g.placed[k] as ChunkGenerator.Placed
			var r := NavigationServer3D.region_create()
			NavigationServer3D.region_set_map(r, map)
			NavigationServer3D.region_set_navigation_mesh(r, p.def.nav_mesh)
			NavigationServer3D.region_set_transform(r, p.xform())
			rids.append(r)
		maps.append([map, rids, g, e])
	await _frames(25)
	await _synced(maps)
	var seen := {}
	for m in maps:
		var g := m[2] as ChunkGenerator
		var e: Dictionary = m[3]
		var a := g.placed[e["a"]] as ChunkGenerator.Placed
		var x := a.exit_world(e["a_exit"])
		var f: Vector3 = x["facing"]
		var p0 := NavigationServer3D.map_get_closest_point(m[0], x["pos"] + f * -2.5)
		var p1 := NavigationServer3D.map_get_closest_point(m[0], x["pos"] + f * 2.5)
		var path := NavigationServer3D.map_get_path(m[0], p0, p1, true)
		seen[x["type"]] = true
		_check(path.size() >= 2 and path[path.size() - 1].distance_to(p1) < 1.0 and p0.distance_to(x["pos"]) < 6.0 and p1.distance_to(x["pos"]) < 6.0, "no nav path across %s seam %s -> %s (%s -> %s)" % [x["type"], a.def.id, (g.placed[e["b"]] as ChunkGenerator.Placed).def.id, p0, p1])
		for r in m[1]:
			NavigationServer3D.free_rid(r)
		NavigationServer3D.free_rid(m[0])
	print("isolated seam pairs tested %d types %s" % [maps.size(), seen.keys()])
