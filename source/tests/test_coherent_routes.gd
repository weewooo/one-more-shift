extends RefCounted
## Count actual repeats over 12 route depths. Ignore forced endpoints and
## short paired lanes, whose dedicated pools have fewer than twelve options.
func run() -> Array:
	var repeats := 0
	var choices := 0
	var aligned := 0
	var pairs := 0
	for seed_id in range(1, 101):
		var g := ChunkGenerator.new(seed_id)
		if not g.generate_chunks(60):
			return ["Seed %d stopped early" % seed_id]
		var last_depth := {}
		for p: ChunkGenerator.Placed in g.placed:
			var d := p.def
			if not p.lane.is_empty() or d.has_tag("start") or d.is_merge():
				continue
			if d.id not in [&"roof_descent", &"street_gate", &"shaft_top"]:
				choices += 1
				if p.depth - last_depth.get(d.id, -100) <= 12:
					repeats += 1
				last_depth[d.id] = p.depth
			var prev := (g.placed[p.prevs[0]] as ChunkGenerator.Placed).def
			if prev.has_tag("start") or prev.has_tag("transit") or d.has_tag("transit"):
				continue
			if prev.id in ChunkGenerator.TRIP_NEXT:
				continue
			pairs += 1
			if prev.biome == d.biome:
				aligned += 1
	print("DISTRICT repeats=", repeats, "/", choices, " same biome=", aligned, "/", pairs)
	# Leave room for library changes while detecting a return to the 43-room
	# baseline (17.3% repeats, 22.1% same-biome transitions over these seeds).
	var issues := []
	if choices == 0 or repeats * 10 > choices:
		issues.append("Excessive reuse within twelve depths")
	if pairs == 0 or aligned * 4 < pairs:
		issues.append("Too few matching district transitions")
	return issues
