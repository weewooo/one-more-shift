extends RefCounted

func run() -> Array:
	var failures := []
	var rooms := ["atrium_garden", "switchyard", "rooftop_run_a"]
	for bad in [null, {}, {"seed": -2, "rooms": rooms}, {"seed": 1.5, "rooms": rooms},
			{"seed": 0, "rooms": ["../../main", "switchyard", "shaft_up"]},
			{"seed": 1, "rooms": ["start_room", "lab_relay", "switchyard"]}]:
		if ChunkGenerator.valid_route(bad):
			failures.append("Accepted invalid custom route")
	if not ChunkGenerator.valid_route(JSON.parse_string(JSON.stringify({"seed": 42, "rooms": rooms}))):
		failures.append("Serialized route cannot be loaded")
	if ChunkGenerator.new(42).build_route(["stairwell_up", "stairwell_up", "stairwell_up"]):
		failures.append("Route exceeded generator height limits")
	var baseline := ChunkGenerator.new(42)
	baseline.generate_chunks(40)
	for id in ChunkLibrary.IDS:
		if id == &"start_room":
			continue
		var route := ChunkGenerator.new(42)
		var sequence := [String(id), "switchyard", "warehouse_hall"]
		if not route.build_route(sequence):
			failures.append("Could not place %s" % id)
			continue
		if not route.placed.any(func(p): return p.def.id == id):
			failures.append("Omitted %s" % id)
		failures.append_array(preload("res://tests/seedcheck_gen.gd").validate(route))
	var a := ChunkGenerator.new(42)
	var b := ChunkGenerator.new(42)
	if not a.build_route(rooms) or not b.build_route(rooms) or not a.generate_chunks(60) or not b.generate_chunks(60) or a.signature() != b.signature():
		failures.append("Custom route failed deterministic continuation")
	var normal := ChunkGenerator.new(42)
	normal.generate_chunks(40)
	if baseline.signature() != normal.signature():
		failures.append("Route editor changed ordinary Endless")
	return failures
