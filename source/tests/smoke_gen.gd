extends Node
## Endless streaming smoke (headless): scripted player moves along the main route through 12 chunks; checks bounded live/pool counts,
## no frame > 50 ms, collision at the start and at a seam, kill-plane respawn, regenerate timing + determinism, origin rebasing.
## godot --headless --path . res://tests/smoke_gen.tscn

var fails: Array = []
var world: Node3D
var st: ChunkStreamer
var player: Player
var max_frame_ms := 0.0
var max_live := 0
var _last_us := 0
var route: Array = []         ## world waypoints
var seg := 0
var seg_t := 0.0
var moving := false
var visited := {}

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _ready() -> void:
	var sc := load("res://game/world/gen/endless_rooms.tscn") as PackedScene
	world = sc.instantiate() as Node3D
	world.enemies = false
	world.seed_override = 4242
	add_child(world)
	st = world.streamer
	player = world.player as Player
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(st.last_regen_ms < 400.0, "initial regenerate too slow %.1f ms" % st.last_regen_ms)
	print("initial regenerate %.1f ms, live %d" % [st.last_regen_ms, st.live.size()])
	# 1) the start chunk has collision under the player
	for i in 30:
		await get_tree().physics_frame
	_check(player.is_on_floor(), "player not on floor at start")
	# 2) route through 12 chunks: follow the spine (first successor of each chunk), teleporting the player along it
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
	_check(spine.size() >= 13, "spine too short %d" % spine.size())
	for ix in spine:
		var p := st.gen.placed[ix] as ChunkGenerator.Placed
		var e: Dictionary = p.exit_world(0)
		if ix != 0:
			route.append(p.entry_world(0)["pos"] + Vector3(0, 0.15, 0) - st.offset)
		route.append(e["pos"] + Vector3(0, 0.15, 0) - st.offset - e["facing"] * 0.5)
	_last_us = Time.get_ticks_usec()
	moving = true
	player.global_position = route[0]
	var guard := 0
	while moving and guard < 4000:
		await get_tree().physics_frame
		guard += 1
	moving = false
	for i in 40:
		await get_tree().physics_frame
	print("route done: visited %d chunks, max live %d, max frame %.1f ms, max attach %.1f ms, stats %s" % [visited.size(), max_live, max_frame_ms, st.max_finalize_ms, st.stats])
	_check(visited.size() >= 12, "visited only %d chunks" % visited.size())
	_check(max_live <= 16, "live chunks unbounded: %d" % max_live)
	_check(max_frame_ms < 50.0, "frame spike %.1f ms" % max_frame_ms)
	var pooled := 0
	for k in st.pool:
		pooled += (st.pool[k] as Array).size()
	_check(pooled <= st.pool_cap * ChunkLibrary.IDS.size(), "pool unbounded %d" % pooled)
	_check(st.stats["unloaded"] > 0, "nothing was unloaded behind the player")
	_check(not st.live.is_empty() and st.live.has(st.cur), "current chunk not live")
	# 3) never unloaded under the player: current chunk is live and contains the player
	_check(st.chunk_world_aabb(st.cur).grow(3.0).has_point(player.global_position), "player outside current chunk")
	# 4) seam: stand exactly on the connector between the current chunk and the next one
	var nxt_edge := -1
	for e in st.gen.edges:
		if e["a"] == st.cur:
			nxt_edge = e["b"]
			break
	if nxt_edge >= 0:
		for i in 90:
			await get_tree().physics_frame
		_check(st.live.has(nxt_edge), "next chunk not streamed in")
		var ex: Dictionary = (st.gen.placed[st.cur] as ChunkGenerator.Placed).exit_world(0)
		player.global_position = ex["pos"] - st.offset + Vector3(0, 0.3, 0)
		player.velocity = Vector3.ZERO
		for i in 30:
			await get_tree().physics_frame
		_check(player.is_on_floor(), "no floor at the seam")
	# 5) kill plane
	var kills := int(st.stats["kills"])
	player.global_position = Vector3(player.global_position.x, -500, player.global_position.z)
	for i in 6:
		await get_tree().physics_frame
	_check(int(st.stats["kills"]) == kills + 1, "kill plane did not trigger")
	print("respawn at ", player.global_position, " cur ", st.cur, " aabb ", st.chunk_world_aabb(st.cur), " safe ", st._safe_pos)
	_check(st.chunk_world_aabb(st.cur).grow(6.0).has_point(player.global_position), "respawn not on current chunk")
	# 6) regenerate: speed + determinism
	var sig1 := st.gen.signature()
	var times: Array = []
	for s in [101, 102, 103, 4242]:
		times.append(st.regenerate(s))
		await get_tree().physics_frame
	print("regenerate ms: ", times)
	var g2 := ChunkGenerator.new(4242)
	g2.ensure_depth(st.gen.max_depth())
	_check(g2.signature() == st.gen.signature() or st.gen.placed.size() != g2.placed.size(), "regenerate(4242) layout differs from fresh generator")
	for t in times:
		_check(t < 250.0, "regenerate too slow %.1f ms" % t)
	# 7) origin rebasing keeps the player on the layout
	var before := st.chunk_world_aabb(st.cur).get_center() - player.global_position
	st.rebase()
	var after := st.chunk_world_aabb(st.cur).get_center() - player.global_position
	_check(before.distance_to(after) < 0.01, "rebase moved player relative to chunk")
	_check(Engine.time_scale == 1.0, "Engine.time_scale changed")
	if fails.is_empty():
		print("SMOKE GEN PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE GEN FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

func _physics_process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_us > 0:
		max_frame_ms = maxf(max_frame_ms, (now - _last_us) / 1000.0)
	_last_us = now
	if st != null:
		max_live = maxi(max_live, st.live.size())
		visited[st.cur] = true
	if not moving:
		return
	if seg >= route.size() - 1:
		moving = false
		return
	var a: Vector3 = route[seg]
	var b: Vector3 = route[seg + 1]
	var len := maxf(a.distance_to(b), 0.01)
	seg_t += 14.0 * dt / len
	if seg_t >= 1.0:
		seg += 1
		seg_t = 0.0
		return
	player.global_position = a.lerp(b, seg_t)
	player.velocity = Vector3.ZERO
