extends RefCounted

func run() -> Array:
	ChunkMats.warm()
	var scene := load("res://game/world/chunks/atrium_garden.tscn") as PackedScene
	var room := ChunkLibrary.build_node(scene)
	if room == null:
		return ["Glasshouse scene failed to build"]
	var failures := room.validate_geometry()
	if room._ent.size() != 1 or room._ext.size() != 1 or room._ext[0].pos != Vector3(0, 0, -42):
		failures.append("Glasshouse connectors changed")
	if room._slots.size() != 10 or room._covers.size() < 8 or room.stair_runs.size() != 4:
		failures.append("Missing combat or stair markers")
	for s in room._slots:
		if not room._marker_ok(s.pos):
			failures.append("Blocked spawn at %s" % s.pos)
	for p in room._anchors:
		if not room._solid_at(p + Vector3.UP * 0.05):
			failures.append("Grapple hook lacks a solid beam at %s" % p)
	if room._anchors.size() != 12 or room._wallrun_n < 2:
		failures.append("Missing traversal surfaces")
	for z in range(-41, 0):
		if not room._marker_ok(Vector3(0, 0, z)):
			failures.append("Blocked ground route at z=%d" % z)
	var panes := 0
	for spec in room._dyn_specs:
		if spec.kind == &"glass":
			panes += 1
			if spec.size.y < 2 or not room._column_free(spec.pos, 0.7, 2.8):
				failures.append("Obstructed isolation window")
	if panes != 2:
		failures.append("Missing breakable window")
	room.free()
	return failures
