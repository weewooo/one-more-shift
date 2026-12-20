extends RefCounted
## Integrated world contract. Use independent connector objects for mutation
## probes. The shared registry and the active movement resource stay immutable.
func run() -> Array:
	var failures := []
	var source := ConnectorDef.make(ConnectorDef.DOOR, false, Vector3.ZERO, Vector3.FORWARD)
	var entry := ConnectorDef.make(ConnectorDef.DOOR, true, Vector3.ZERO, Vector3.BACK)
	if not source.accepts(entry) or entry.accepts(source) or source.accepts(source):
		failures.append("Socket direction contract")
	for edit in [["movement", &"break_glass"], ["clearance", Vector2(0.55, 3.5)],
			["clearance", Vector2(3.0, 1.65)], ["clearance", Vector2(4, 4)], ["facing", Vector3.UP],
			["stream_boundary", &"exterior"], ["prefetch_m", -1.0], ["prefetch_m", INF],
			["pos", Vector3.INF], ["type", &"unregistered"]]:
		var broken := entry.duplicate() as ConnectorDef
		broken.set(edit[0], edit[1])
		if source.accepts(broken):
			failures.append("Accepted incompatible field " + str(edit[0]))
	var window := ConnectorDef.make(ConnectorDef.WINDOW, false, Vector3.ZERO, Vector3.FORWARD)
	var room := ChunkDef.new()
	room.exits = [window]
	if room.has_walkable_exit():
		failures.append("Glass cannot be the only passage")
	room.exits.append(source)
	if not room.has_walkable_exit():
		failures.append("Open bypass not recognized")
	for d: ChunkDef in ChunkLibrary.all():
		if not d.has_walkable_exit():
			failures.append("No unrestricted exit in " + d.id)
		for c: ConnectorDef in d.entries + d.exits:
			if not c.usable():
				failures.append("Invalid socket in " + d.id)
			if c.type != ConnectorDef.DOOR and c.prefetch_m <= 0.0:
				failures.append("Missing prefetch margin in " + d.id)
	for pair in [[&"lab_corridor", &"lab_relay"], [&"atrium_rise", &"atrium_sink"],
			[&"garage_deck", &"garage_climb"], [&"rooftop_run_a", &"rooftop_run_b"]]:
		if ChunkLibrary.get_def(pair[0]).layout_key() != ChunkLibrary.get_def(pair[1]).layout_key():
			failures.append("Ungrouped layouts " + str(pair))
	var hall := ChunkLibrary.get_def(&"warehouse_hall")
	var exchange := ChunkLibrary.get_def(&"dispatch_sorter")
	if not ChunkGenerator._fits_area(hall, exchange, 1) or ChunkGenerator._fits_area(hall, exchange, 2):
		failures.append("Exchange needs two free rooms before the next junction")
	var g := ChunkGenerator.new(42)
	if not g.build_route(["dispatch_sorter", "roof_helipad", "tram_depot"]):
		failures.append("Connected custom trip failed")
		return failures
	for edge in g.edges:
		var a := (g.placed[edge.a] as ChunkGenerator.Placed).exit_world(edge.a_exit)
		var b := (g.placed[edge.b] as ChunkGenerator.Placed).entry_world(edge.b_entry)
		if not ChunkGenerator._paired(a, b) or a.stream_boundary != b.stream_boundary:
			failures.append("Connected mismatched world sockets")
		b.pos += Vector3.UP * 0.25
		if ChunkGenerator._paired(a, b):
			failures.append("Accepted a floating threshold")
	return failures
