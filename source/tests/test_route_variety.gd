extends RefCounted
## A fork with the same rooms in reverse order gives the player little reason to choose.
func run() -> Array:
	var failures := []
	var forks := 0
	var same_pool := 0
	for seed_id in range(1, 33):
		var g := ChunkGenerator.new(seed_id)
		if not g.generate_chunks(60):
			failures.append("seed %d failed to generate" % seed_id)
			continue
		var left: Array[String] = []
		var right: Array[String] = []
		for p: ChunkGenerator.Placed in g.placed:
			if p.lane == "A":
				left.append(String(p.def.id))
			elif p.lane == "B":
				right.append(String(p.def.id))
			elif p.def.is_merge():
				forks += 1
				if left.is_empty() or right.is_empty() or left[0] == right[0]:
					failures.append("seed %d merge %d lacks distinct entrances" % [seed_id, p.id])
				left.sort()
				right.sort()
				if left == right:
					same_pool += 1
				left.clear()
				right.clear()
	# Allow occasional fallback when a recent connector restricts the available rooms.
	if forks == 0 or same_pool * 20 > forks:
		failures.append("%d of %d forks offer the same set of rooms" % [same_pool, forks])
	return failures
