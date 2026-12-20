extends RefCounted

const Route := preload("res://game/world/coop_route.gd")

func run() -> Array:
	var failures := []
	var room := Node3D.new()
	var safety := FallGuard.new()
	room.add_child(safety)
	var seen := {}
	var first := {}
	for stage in range(1, Route.IDS.size() + 2):
		var result := Route.build(room, 17, stage)
		var chunk := room.get_node_or_null("CoopRoom") as ChunkBase
		if result.is_empty() or chunk == null:
			failures.append("Missing co-op stage %d" % stage)
			break
		if stage == 1:
			first = result
		if stage > Route.IDS.size() and result.id == Route.room_id(17, stage - 1):
			failures.append("Repeated a room across decks")
		seen[result.id] = true
		if result.posts.size() != 4 or room.get_child_count() != 2 or safety.get_parent() != room:
			failures.append("Wrong co-op guard count or stale geometry")
		var points: Array = [result.spawn + Vector3.RIGHT * 0.7, result.spawn - Vector3.RIGHT * 0.7, result.exit]
		points.append_array(result.posts)
		for p in points:
			if not chunk._marker_ok(p):
				failures.append("Unusable position %s in %s" % [p, result.id])
		for item in chunk._dyn.get_children():
			if not item is Light3D:
				failures.append("Co-op spawned a dynamic hazard")
	if seen.size() != Route.IDS.size():
		failures.append("Not all co-op rooms are reachable")
	if Route.build(room, 17, 1) != first:
		failures.append("Co-op rotation did not reproduce its opening")
	for seed_value in 64:
		var prev := &""
		for n in range(1, 32):
			var id := Route.room_id(seed_value, n)
			if id == prev or id != Route.room_id(seed_value, n):
				failures.append("Unstable or repeated stage")
			prev = id
	room.free()
	return failures
