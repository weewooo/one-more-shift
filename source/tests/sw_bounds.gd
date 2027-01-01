extends Node
## Exercise real streamed geometry, the player's collision mask and every registered socket.
var errors: Array[String] = []
var streamer: ChunkStreamer

func _check(ok: bool, message: String) -> void:
	if not ok:
		errors.append(message)

func _blocked(centre: Vector3, dir: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(centre - dir, centre + dir, FallGuard.CLIP_LAYER)
	return not streamer.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _ready() -> void:
	var game := preload("res://game/world/gen/endless_rooms.tscn").instantiate()
	# This test walks straight across two 12 m rooms. Railway districts turn 90 degrees.
	var lib := ChunkLibrary.all()
	for candidate in range(1, 33):
		var gen := ChunkGenerator.new(candidate, lib)
		if gen.generate_chunks(8) and gen.placed[2].def.is_fork() and gen.placed[2].def.id != &"railway_fork":
			game.seed_override = candidate
			break
	if game.seed_override <= 0:
		game.free()
		_check(false, "Missing straight fork fixture")
		_finish()
		return
	game.enemies = false
	add_child(game)
	streamer = game.streamer
	streamer.set_physics_process(false)
	var player := game.player as CharacterBody3D
	player.set_physics_process(false)
	await get_tree().physics_frame
	if not streamer.live.has(0) or not streamer.live.has(1):
		_check(false, "Missing opening on straight fork seed")
		_finish()
		return
	_check(ChunkLibrary.build_node(preload("res://game/world/hazards/spike_wall.tscn")) == null, "Accepted non-room root")
	_check(ChunkLibrary.build_node(null) == null, "Accepted absent scene")
	_check(ChunkLibrary.all().size() == ChunkLibrary.IDS.size(), "Incomplete library")
	var start := (streamer.gen.placed[0] as ChunkGenerator.Placed).def
	var exit_port := start.exits[0] as ConnectorDef
	var seam := streamer.chunk_world_pos(0, exit_port.pos)
	var centre := seam + Vector3.UP
	var dir := exit_port.facing
	_check((player.collision_mask & FallGuard.CLIP_LAYER) != 0, "Player ignores player_clip")
	_check(not _blocked(centre, dir), "Loaded seam is closed")
	_check(_blocked(Vector3(start.bounds.end.x, start.bounds.end.y + 5.0, -4.0), Vector3.RIGHT), "Open side above walls")
	streamer._release(1)
	await get_tree().physics_frame
	_check(_blocked(centre, dir), "Missing neighbour left start open")
	var from := Transform3D(Basis.IDENTITY, seam - dir + Vector3.UP * 0.1)
	_check(player.test_move(from, dir * 2.0), "Player capsule passed the sealed door")
	# The original failure saved the protruding seam plate as a checkpoint.
	var old_lip := seam + dir * 0.47 + Vector3.UP * 0.1
	_check(streamer._standing_spot(0, old_lip) == Vector3.INF, "Accepted the old unsupported checkpoint")
	streamer._safe_pos = old_lip
	player.global_position = seam + Vector3.DOWN * 500.0
	streamer._kill_plane_check()
	_check(streamer._standing_spot(0, player.global_position) != Vector3.INF, "Respawn has no free supported floor")
	for i in 45:
		streamer._kill_plane_check()
	_check(streamer.stats.kills == 1, "Repeated respawn after one fall")
	streamer._attach(1, streamer._acquire(1))
	await get_tree().physics_frame
	_check(not _blocked(centre, dir), "Reload did not open the exit")
	player.global_position = seam + dir * 1.2 + Vector3.UP * 0.1
	streamer._update_current()
	await get_tree().physics_frame
	_check(streamer.cur == 1 and not _blocked(centre, dir), "Live return route blocked")
	streamer._release(0)
	await get_tree().physics_frame
	_check(_blocked(centre, dir), "Unloaded return route still open")
	streamer._attach(0, streamer._acquire(0))
	await get_tree().physics_frame
	_check(not _blocked(centre, dir), "Reattached return route still blocked")
	await _check_all_ports()
	await _check_return_route(player)
	_finish()

func _walk(player: CharacterBody3D, destination: Vector3, expected: Array) -> bool:
	var start := player.global_position
	var direction := (destination - start) * Vector3(1, 0, 1)
	var distance := direction.length()
	direction = direction.normalized()
	var visited := {}
	for tick in ceili(distance * Engine.physics_ticks_per_second / 6.0) + 30:
		await get_tree().physics_frame
		visited[streamer.cur] = true
		if (player.global_position - start).dot(direction) >= distance - 0.08:
			break
		player.velocity = direction * 12.0 + Vector3.DOWN * 3.0
		player.move_and_slide()
	player.velocity = Vector3.ZERO
	var ok := (player.global_position - start).dot(direction) >= distance - 0.2
	for idx in expected:
		ok = ok and visited.has(idx)
	_check(ok, "Walk blocked at %s, expected %s, reached %s" % [player.global_position, expected, visited.keys()])
	return ok

func _check_return_route(player: CharacterBody3D) -> void:
	# The opening fork has two complete 12 m rooms on each side before the merge.
	var merge: ChunkGenerator.Placed
	for p: ChunkGenerator.Placed in streamer.gen.placed:
		if p.def.is_merge():
			merge = p
			break
	if merge == null or merge.prevs.size() != 2:
		_check(false, "Missing first merge")
		return
	var route := streamer.gen.placed
	var lanes := []
	var first: ChunkGenerator.Placed
	var last: ChunkGenerator.Placed
	for idx in merge.prevs:
		var b := route[idx] as ChunkGenerator.Placed
		var a := route[b.prevs[0]] as ChunkGenerator.Placed
		lanes.append_array([a.id, b.id])
		# The underpass has a separate trench. Walk the other lane's through route.
		if a.def.id != &"underpass" and b.def.id != &"underpass":
			first = a
			last = b
	if first == null:
		_check(false, "No straight walking route")
		return
	var fork: int = first.prevs[0]
	streamer.set_physics_process(true)
	for tick in 180:
		await get_tree().physics_frame
		if streamer.live.has(fork):
			break

	var rear: Vector3 = first.entry_world(0).pos - streamer.offset
	var direction: Vector3 = last.exit_world(0).facing
	var finish: Vector3 = last.exit_world(0).pos - streamer.offset + direction * 1.6
	streamer._teleport(rear - direction * 1.2 + Vector3.UP * 0.08)
	for tick in 240:
		await get_tree().physics_frame
		if streamer.live.has(merge.id) and (streamer.live[merge.id] as ChunkBase)._dyn_state == 2:
			break
	for idx in lanes:
		_check(streamer.live.has(idx), "Missing forward lane %s" % idx)
	var reached: bool = await _walk(player, finish, [first.id, last.id, merge.id])
	if not reached:
		return
	for tick in 120:
		await get_tree().physics_frame
		if streamer._rear_depth == first.depth and not streamer.live.has(fork):
			break
	_check(streamer._safe_depth == merge.depth and streamer._rear_depth == first.depth, "Incorrect retained range")
	_check(not streamer.live.has(fork), "Third previous room still attached")
	for idx in lanes:
		_check(streamer.live.has(idx) and (streamer.live[idx] as ChunkBase)._dyn_state == 2, "Lost lane %s" % idx)
	reached = await _walk(player, rear + direction * 0.9, [last.id, first.id])
	if not reached:
		return
	var shutter := (streamer.live[first.id] as Node).get_node_or_null("RouteSeal0/Shutter") as MeshInstance3D
	_check(shutter != null and shutter.mesh != null and shutter.is_visible_in_tree(), "Missing visible rear shutter")
	_check(_blocked(rear + Vector3.UP, direction), "Sealed route has no clip")
	var query := PhysicsRayQueryParameters3D.create(rear + Vector3.UP + direction, rear + Vector3.UP - direction, 1)
	var hit := streamer.get_world_3d().direct_space_state.intersect_ray(query)
	_check(not hit.is_empty() and hit.collider.name == "Block", "Shots can cross the retired connector")
	_check(player.test_move(player.global_transform, -direction * 2.0), "Retired connector still traversable")
	var shift := player.global_position * Vector3(1, 0, 1)
	streamer.rebase()
	await get_tree().physics_frame
	_check(_blocked(rear - shift + Vector3.UP, direction), "Rebase lost rear shutter")
	await _walk(player, finish - shift, [last.id, merge.id])
	_check(streamer._rear_depth == first.depth and not streamer.live.has(fork), "Return walk reopened the third room")
	_check(streamer.stats.kills == 1, "Unexpected fall during traversal")
	print("SW RETURN lane=", first.lane, " rear=", streamer._rear_depth, " peak=", streamer._safe_depth)
	streamer.regenerate(42)
	_check(streamer._rear_depth == 0 and streamer._safe_depth == 0 and streamer._seals.is_empty(), "Restart retained old shutters")

func _check_all_ports() -> void:
	# Separate guards in empty space. Probe all opening heights and orientations without world walls.
	var bodies: Array[StaticBody3D] = []
	var sockets := []
	for def: ChunkDef in ChunkLibrary.all():
		var body := ChunkStreamer._make_rim(def)
		body.position = Vector3(100.0 + bodies.size() * 100.0, 0, 0)
		bodies.append(body)
		add_child(body)
		var ports := def.entries + def.exits
		for i in ports.size():
			var port := ports[i] as ConnectorDef
			var at := body.position + port.pos + Vector3.UP
			var gate := body.get_node("Gate%d" % i) as CollisionShape3D
			sockets.append([gate, at, port.facing, def.id])
			if port.type == ConnectorDef.ROOFTOP or port.type == ConnectorDef.STREET:
				var x := 3.2 if port.type == ConnectorDef.ROOFTOP else 7.0
				sockets.append([gate, at + Vector3.UP * 6 + port.facing.cross(Vector3.UP) * x, port.facing, def.id])
	await get_tree().physics_frame
	for entry in sockets:
		_check(_blocked(entry[1], entry[2]), "No seal on %s" % entry[3])
	for entry in sockets:
		entry[0].disabled = true
	await get_tree().physics_frame
	for entry in sockets:
		_check(not _blocked(entry[1], entry[2]), "Blocked opening on %s" % entry[3])
	for body in bodies:
		body.free()
	print("SW BOUNDS rooms=", bodies.size(), " probes=", sockets.size())

func _finish() -> void:
	print("SW BOUNDS ", "PASS" if errors.is_empty() else "FAIL", " ", errors)
	get_node("/root/AudioDirector").quit_game(int(not errors.is_empty()))
