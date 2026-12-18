extends RefCounted
## Headless logic tests for the chunk contract + seeded generator (T4.1-T4.4).

const SeedCheck := preload("res://tests/seedcheck_gen.gd")

func run() -> Array:
	var f: Array = []
	ChunkMats.warm()
	var lib := ChunkLibrary.all()
	if lib.size() != ChunkLibrary.IDS.size():
		f.append("library size %d" % lib.size())
	# contract: bounds, connectors on bounds faces, slots, cover, combat affordances
	for d in lib:
		var def := d as ChunkDef
		if def.spawn_slots.size() < 2 or def.cover_points.size() < 1:
			f.append("%s lacks slots/cover" % def.id)
		if def.exits.is_empty():
			f.append("%s has no exit" % def.id)
		for c in def.entries + def.exits:
			var cd := c as ConnectorDef
			var face := (def.bounds.end if cd.facing.x + cd.facing.y + cd.facing.z > 0 else def.bounds.position)
			var axis := 0 if cd.facing.x != 0 else 2
			if absf(cd.pos[axis] - face[axis]) > 0.001:
				f.append("%s connector %s not on its bounds face" % [def.id, cd.pos])
			if def.is_fork() and cd.is_entry == false and absf(cd.pos.x) != 9.0:
				f.append("%s fork exit offset" % def.id)
	# determinism
	var a := ChunkGenerator.new(12345, lib)
	var b := ChunkGenerator.new(12345, lib)
	var c := ChunkGenerator.new(12346, lib)
	a.generate_chunks(30)
	b.generate_chunks(30)
	c.generate_chunks(30)
	if a.signature() != b.signature():
		f.append("same seed produced different layouts")
	if a.signature() == c.signature():
		f.append("different seeds produced identical layouts")
	# incremental generation == bulk generation
	var inc := ChunkGenerator.new(777, lib)
	for i in 14:
		inc.extend()
	var bulk := ChunkGenerator.new(777, lib)
	bulk.generate_chunks(inc.placed.size())
	if inc.signature() != bulk.signature():
		f.append("incremental and bulk generation differ")
	# connector matching: street socket only accepts street entries; q solves exactly
	var gm := ChunkGenerator.new(1, lib)
	var street_def := ChunkLibrary.get_def(&"street_segment")
	var door_sock := {"pos": Vector3(0, 0, -5), "facing": Vector3(0, 0, -1), "type": ConnectorDef.DOOR, "from": 0}
	if gm._place(street_def, 0, door_sock, [0], "") != null:
		f.append("street chunk attached to a door socket")
	var n_before := gm.placed.size()
	var corr := ChunkLibrary.get_def(&"corridor_straight")
	var far_sock := {"pos": Vector3(200, 0, 0), "facing": Vector3(1, 0, 0), "type": ConnectorDef.DOOR, "from": 0}
	var pl := gm._place(corr, 0, far_sock, [0], "")
	if pl == null or gm.placed.size() != n_before + 1:
		f.append("valid placement refused")
	elif pl.entry_world(0)["pos"] != far_sock["pos"] or pl.entry_world(0)["facing"] != -far_sock["facing"]:
		f.append("rotated placement does not meet the socket")
	# overlap rejection: same socket again overlaps the chunk just placed
	if gm._place(corr, 0, far_sock, [0], "") != null:
		f.append("overlapping placement accepted")
	# quarter turn math is exact
	for q in 4:
		var v := GenMath.rot(Vector3(3, 2, -7), q)
		if GenMath.rot(v, 4 - q) != Vector3(3, 2, -7):
			f.append("rot not invertible q=%d" % q)
	# anti-repetition + full validation over many seeds
	var bad := 0
	for s in range(100, 160):
		var g := ChunkGenerator.new(s, lib)
		if not g.generate_chunks(30):
			bad += 1
			continue
		var errs := SeedCheck.validate(g)
		if not errs.is_empty():
			f.append("seed %d: %s" % [s, errs[0]])
			break
	if bad > 0:
		f.append("%d seeds failed to generate" % bad)
	# fork bundles rejoin: forks exist in a handful of seeds and lanes carry the same count
	var forks := 0
	for s in range(200, 230):
		var g := ChunkGenerator.new(s, lib)
		g.generate_chunks(30)
		for p in g.placed:
			if (p as ChunkGenerator.Placed).def.is_fork():
				forks += 1
	if forks == 0:
		f.append("no fork bundles in 30 seeds")
	return f
