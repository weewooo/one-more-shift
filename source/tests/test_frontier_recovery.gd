extends RefCounted

func _room(id: StringName, height := 4.0, start := false) -> ChunkDef:
	var d := ChunkDef.new()
	d.id = id
	d.bounds = AABB(Vector3(-3, -0.5, -18), Vector3(6, height, 18))
	if start:
		d.tags = PackedStringArray(["start"])
	else:
		d.entries.append(ConnectorDef.make(ConnectorDef.DOOR, true, Vector3.ZERO, Vector3.BACK))
	d.exits.append(ConnectorDef.make(ConnectorDef.DOOR, false, Vector3(0, 0, -18), Vector3.FORWARD))
	return d

func _rescue(f: Array) -> String:
	var g := ChunkGenerator.new(81, [_room(&"origin", 4.0, true), _room(&"fixed")])
	if not g.ensure_depth(1):
		f.append("fixture failed before commitment")
		return ""
	g.commit_depth(1)
	var fixed := g.placed[1] as ChunkGenerator.Placed
	var edge: Dictionary = g.edges[0].duplicate()
	for i in 12:
		g.defs.append(_room(StringName("too_high_%d" % i), 40.0))
	var valid := _room(&"valid")
	valid.weight = 1e-12
	g.defs.append(valid)
	# Simulate a previous failed branch leaving a stale ban at a fixed socket.
	g.bans[g.steps.size()] = ["valid"]
	if not g.ensure_depth(2) or g.dead or g.recoveries != 1:
		f.append("weighted candidate exhaustion was not repaired")
		return ""
	if g.placed.size() != 3 or g.edges.size() != 2 or g.placed[1] != fixed or g.edges[0] != edge:
		f.append("recovery changed committed geometry or graph")
		return ""
	var next := g.placed[2] as ChunkGenerator.Placed
	var a := fixed.exit_world(0)
	var b := next.entry_world(0)
	if next.def != valid or g.edges[1].a != 1 or g.edges[1].b != 2 or a.pos != b.pos or a.facing != -b.facing or GenMath.overlaps(fixed.aabb, next.aabb):
		f.append("recovery did not attach a valid room")
	if g.request_ceiling() != 1:
		f.append("last reversible step was exposed")
	return g.signature()

func run() -> Array:
	var f := []
	var signature := _rescue(f)
	if signature != _rescue(f):
		f.append("same seed produced different recovery")
	var blocked := ChunkGenerator.new(19, [_room(&"origin", 4.0, true), _room(&"only")])
	for i in 4:
		if not blocked.extend():
			break
	if not blocked.dead or blocked.placed.size() != 1 or not blocked.edges.is_empty():
		f.append("impossible library replayed an exhausted branch")
	var g := ChunkGenerator.new(101)
	if not g.ensure_depth(1) or g.request_ceiling() != 1:
		f.append("first fork must stay reversible as a bundle")
	if not g.ensure_depth(ChunkGenerator.FIRST_MERGE_DEPTH + 1) or g.request_ceiling() < ChunkGenerator.FIRST_MERGE_DEPTH:
		f.append("streamer cannot load both fork lanes after further progress")
	var left := ChunkGenerator.Placed.new()
	var right := ChunkGenerator.Placed.new()
	right.id = 1
	left.aabb = AABB(Vector3(-11, 0, -1), Vector3(2, 2, 2))
	right.aabb = AABB(Vector3(9, 0, -1), Vector3(2, 2, 2))
	if not ChunkStreamer.prefer_room(right, left, Vector3.RIGHT * 10) or not ChunkStreamer.prefer_room(left, right, Vector3.LEFT * 10):
		f.append("lateral motion should favor the approaching lane")
	right.depth = 1
	if ChunkStreamer.prefer_room(right, left, Vector3.RIGHT * 10) or not ChunkStreamer.prefer_room(left, right, Vector3.INF):
		f.append("motion bypassed a required room")
	if ChunkStreamer.motion_bonus(-12.0) != 0 or ChunkStreamer.motion_bonus(20.0) <= ChunkStreamer.motion_bonus(10.0):
		f.append("approach speed did not adjust prefetch")
	return f
