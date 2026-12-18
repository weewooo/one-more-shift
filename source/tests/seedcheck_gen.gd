extends SceneTree
## Bulk seed validator: godot --headless --path . -s tests/seedcheck_gen.gd -- [seeds] [chunks] [first_seed]
## Per seed: deterministic generation of N chunks, then connectivity (start -> deepest chunk through connector edges), no AABB
## overlaps, every edge joins an exit and an entry with identical world position, opposite facing and equal type, every exit except
## the single frontier is connected, every chunk has >= 2 spawn slots + cover, anti-repetition window, variety stats.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n_seeds := int(args[0]) if args.size() > 0 else 2000
	var n_chunks := int(args[1]) if args.size() > 1 else 30
	var first := int(args[2]) if args.size() > 2 else 1
	var t0 := Time.get_ticks_msec()
	ChunkMats.warm()
	var lib := ChunkLibrary.all()
	var errors: Array = []
	var usage := {}
	var biomes := {}
	var forks := 0
	var backtracks := 0
	var total_chunks := 0
	var depth_sum := 0
	for s in range(first, first + n_seeds):
		var g := ChunkGenerator.new(s, lib)
		if not g.generate_chunks(n_chunks):
			errors.append("seed %d: generation failed after %d chunks" % [s, g.placed.size()])
			continue
		backtracks += g.failures
		var errs := validate(g)
		for e in errs:
			errors.append("seed %d: %s" % [s, e])
		for p in g.placed:
			var pl := p as ChunkGenerator.Placed
			usage[pl.def.id] = usage.get(pl.def.id, 0) + 1
			biomes[pl.def.biome] = biomes.get(pl.def.biome, 0) + 1
			if pl.def.is_fork():
				forks += 1
		total_chunks += g.placed.size()
		depth_sum += g.max_depth()
		if errors.size() > 40:
			break
	var ms := Time.get_ticks_msec() - t0
	print("SEEDCHECK seeds=%d chunks/seed>=%d total_chunks=%d forks=%d backtracks=%d avg_depth=%.1f time=%d ms (%.2f ms/seed)" % [n_seeds, n_chunks, total_chunks, forks, backtracks, float(depth_sum) / maxf(1, n_seeds), ms, float(ms) / maxf(1, n_seeds)])
	var keys := usage.keys()
	keys.sort()
	var line := ""
	for k in keys:
		line += "%s=%d " % [k, usage[k]]
	print("usage: " + line)
	line = ""
	for k in biomes.keys():
		line += "%s=%d " % [k, biomes[k]]
	print("biomes: " + line)
	for e in errors.slice(0, 30):
		printerr("FAIL " + str(e))
	if errors.is_empty():
		print("SEEDCHECK PASSED")
		quit(0)
	else:
		print("SEEDCHECK FAILED (%d failures)" % errors.size())
		quit(1)

static func validate(g: ChunkGenerator) -> Array:
	var errs: Array = []
	var pl := g.placed
	# overlaps
	for i in pl.size():
		for j in range(i + 1, pl.size()):
			if GenMath.overlaps((pl[i] as ChunkGenerator.Placed).aabb, (pl[j] as ChunkGenerator.Placed).aabb):
				errs.append("overlap %d(%s) %d(%s)" % [i, (pl[i] as ChunkGenerator.Placed).def.id, j, (pl[j] as ChunkGenerator.Placed).def.id])
	# slots + cover + combat affordance
	for p in pl:
		var d := (p as ChunkGenerator.Placed).def
		if d.spawn_slots.size() < 2:
			errs.append("%s has < 2 spawn slots" % d.id)
		if d.cover_points.size() < 1:
			errs.append("%s has no cover" % d.id)
	# edges: connector match
	var exit_used := {}
	var entry_used := {}
	var adj := {}
	for e in g.edges:
		var a := pl[e["a"]] as ChunkGenerator.Placed
		var b := pl[e["b"]] as ChunkGenerator.Placed
		var x := a.exit_world(e["a_exit"])
		var n := b.entry_world(e["b_entry"])
		if x["pos"] != n["pos"]:
			errs.append("edge %d->%d positions differ %s %s" % [e["a"], e["b"], x["pos"], n["pos"]])
		if x["facing"] != -n["facing"]:
			errs.append("edge %d->%d facing mismatch" % [e["a"], e["b"]])
		if x["type"] != n["type"]:
			errs.append("edge %d->%d type mismatch %s/%s" % [e["a"], e["b"], x["type"], n["type"]])
		exit_used["%d:%d" % [e["a"], e["a_exit"]]] = true
		entry_used["%d:%d" % [e["b"], e["b_entry"]]] = true
		if not adj.has(e["a"]):
			adj[e["a"]] = []
		adj[e["a"]].append(e["b"])
	# no dead ends: every entry (except the start's) and every exit except the frontier one is connected
	var open_exits := 0
	for i in pl.size():
		var d := (pl[i] as ChunkGenerator.Placed).def
		for j in d.entries.size():
			if not entry_used.has("%d:%d" % [i, j]):
				errs.append("chunk %d entry %d unconnected" % [i, j])
		for j in d.exits.size():
			if not exit_used.has("%d:%d" % [i, j]):
				open_exits += 1
	if open_exits != 1:
		errs.append("expected exactly 1 open exit (frontier), found %d" % open_exits)
	# connectivity start -> deepest
	var seen := {0: true}
	var queue: Array = [0]
	while not queue.is_empty():
		var c: int = queue.pop_front()
		for nx in adj.get(c, []):
			if not seen.has(nx):
				seen[nx] = true
				queue.append(nx)
	if seen.size() != pl.size():
		errs.append("only %d of %d chunks reachable from start" % [seen.size(), pl.size()])
	if not seen.has(g.frontier["from"]):
		errs.append("frontier chunk unreachable")
	# anti-repetition: along every edge chain, no same id within 3 consecutive chunks
	for i in pl.size():
		var p := pl[i] as ChunkGenerator.Placed
		var window := [p.def.id]
		var level: Array = [i]
		for k in 2:
			var nxt: Array = []
			for ix in level:
				for pv in (pl[ix] as ChunkGenerator.Placed).prevs:
					nxt.append(pv)
			for ix in nxt:
				if (pl[ix] as ChunkGenerator.Placed).def.id == p.def.id:
					errs.append("repeat %s within 3 at %d" % [p.def.id, i])
			level = nxt
	return errs
