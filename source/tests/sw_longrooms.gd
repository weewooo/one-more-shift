extends Node
## Standalone headless contract: registered dimensions, selectable long rooms and rejoining 12 m lanes.
const Seeds := preload("res://tests/seedcheck_gen.gd")
const NEW_ROOMS := [&"pumphouse", &"turbine_hall", &"freight_terminal", &"works_crossing", &"bunker_exchange"]
const OPENING_SEEDS := {28: &"works_crossing", 29: &"bunker_exchange"}
const MIN_LENGTH := {
	&"tram_depot": 48.0, &"signal_tower": 50.0, &"pumping_station": 42.0, &"water_treatment": 42.0,
	&"drydock": 52.0, &"press_foundry": 52.0, &"roof_helipad": 52.0, &"quarry_edge": 52.0,
	&"warehouse_hall": 36.0, &"warehouse_fork": 36.0, &"warehouse_merge": 36.0,
	&"factory_floor": 40.0, &"factory_fork": 40.0, &"factory_merge": 40.0,
	&"garage_deck": 48.0, &"garage_climb": 48.0, &"loading_dock": 36.0,
	&"atrium_hall": 42.0, &"atrium_garden": 42.0, &"atrium_rise": 42.0, &"atrium_sink": 42.0,
	&"street_courtyard": 44.0, &"switchyard": 52.0, &"street_segment": 48.0,
	&"split_fork_up": 36.0, &"split_fork_down": 36.0, &"split_merge_up": 36.0, &"split_merge_down": 36.0,
	&"rooftop_run_a": 32.0, &"rooftop_run_b": 32.0, &"shaft_up": 24.0,
}
var errors := []

func _ready() -> void:
	var lib := ChunkLibrary.all()
	var seen := {}
	var visits := {}
	for d: ChunkDef in lib:
		if seen.has(d.id) or ChunkLibrary.get_def(d.id) != d:
			errors.append("Duplicate or mismatched id " + d.id)
		seen[d.id] = true
		if d.has_tag("lane") and (not ChunkGenerator._is_fork_lane(d) or d.bounds.size.z != 12.0):
			errors.append("Invalid 12 m lane " + d.id)
	if seen.size() != ChunkLibrary.IDS.size() or seen.size() < 51:
		errors.append("Registered variants: %d" % seen.size())
	for id in MIN_LENGTH.keys() + NEW_ROOMS:
		var d := ChunkLibrary.get_def(id)
		if d == null or d.entries.is_empty() or d.exits.is_empty():
			errors.append("Missing room or sockets: " + id)
			continue
		if d.bounds.size.z < MIN_LENGTH.get(id, 48.0):
			errors.append("%s too short: %.2f m" % [id, d.bounds.size.z])
		for a: ConnectorDef in d.entries:
			for b: ConnectorDef in d.exits:
				if a.pos.z != d.bounds.end.z or b.pos.z != d.bounds.position.z or a.facing != Vector3.BACK or b.facing != Vector3.FORWARD:
					errors.append("Connector off end plane: " + id)
		if id in NEW_ROOMS:
			if d.weight <= 0.0 or d.has_tag("lane") or d.entries.size() != 1 or d.exits.size() != 1 \
					or d.entries[0].type != ConnectorDef.DOOR or d.exits[0].type != ConnectorDef.DOOR \
					or not is_equal_approx(ChunkGenerator.route_len(d), 84.75 if id == &"works_crossing" else d.bounds.size.z):
				errors.append("Invalid main-path room: " + id)
	var crossing := ChunkLibrary.get_def(&"works_crossing")
	var bunker := ChunkLibrary.get_def(&"bunker_exchange")
	if crossing == null or bunker == null:
		printerr("Missing featured combat rooms")
		get_tree().quit(1)
		return
	if not crossing.has_tag("threshold") or crossing.bounds.size.x < 64 or crossing.bounds.size.z < 64:
		errors.append("The open crossing needs a 64 m square site and actual hall thresholds")
	if bunker.bounds.size.x < 32 or bunker.bounds.size.z < 52:
		errors.append("The exchange needs the full 32 by 52 m site")
	var gaps := [0, 0, 0, 0]
	var openings := {}
	var turns := {}
	var played := {}
	var trips := {}
	var examples := {}
	for seed_id in range(1, 101):
		var g := ChunkGenerator.new(seed_id, lib)
		if not g.generate_chunks(60):
			errors.append("Dead end at seed %d" % seed_id)
			break
		var issues := Seeds.validate(g)
		if not issues.is_empty():
			errors.append("Seed %d: %s" % [seed_id, issues[0]])
			break
		_check_trips(g)
		var opening := g.placed[1] as ChunkGenerator.Placed
		if OPENING_SEEDS.has(seed_id):
			examples[seed_id] = opening.def.id
			if opening.def.id != OPENING_SEEDS[seed_id]:
				errors.append("Unexpected first room %s at seed %d" % [opening.def.id, seed_id])
			var streamed := ChunkGenerator.new(seed_id, lib)
			if not streamed.ensure_depth(1):
				errors.append("Opening failed at seed %d" % seed_id)
				break
			streamed.commit_depth(1)
			if not streamed.generate_chunks(60) or streamed.signature() != g.signature():
				errors.append("Streamed layout differs at seed %d" % seed_id)
		var junction := g.placed[2] as ChunkGenerator.Placed
		if opening.def.bounds.size.x < 24.0 or opening.def.has_tag("transit") or not opening.def.has_tag("combat_room"):
			errors.append("Seed %d lacks a wide opening room" % seed_id)
		if not junction.def.is_fork() or junction.depth != 2:
			errors.append("Seed %d lacks a fork after the first room" % seed_id)
		var branches := {}
		for edge in g.edges:
			if edge.a == junction.id:
				branches[edge.a_exit] = (g.placed[edge.b] as ChunkGenerator.Placed).def.id
		if branches.size() != 2 or branches.get(0) == branches.get(1):
			errors.append("Seed %d lacks distinct left and right routes" % seed_id)
		openings[opening.def.id] = true
		var gap := 0
		for p: ChunkGenerator.Placed in g.placed:
			played[p.def.id] = true
			if p.def.id in [&"street_segment", &"street_courtyard", &"switchyard", &"tram_depot", &"signal_tower", &"rooftop_run_a", &"rooftop_run_b", &"roof_helipad", &"shaft_top"]:
				trips[p.def.id] = trips.get(p.def.id, 0) + 1
			var direction: float = p.def.exits[0].facing.x
			if direction != 0.0:
				turns[direction] = turns.get(direction, 0) + 1
			if p.def.has_tag("start") or p.def.is_merge():
				continue
			if not p.lane.is_empty():
				if p.def.has_tag("district_lane"):
					var lengths := {&"shop_street": 30.0, &"pine_trail": 28.0, &"walkup_block": 60.0, &"ranger_outpost": 58.0}
					var length: float = lengths.get(p.def.id, -1.0)
					if ChunkGenerator.route_len(p.def) != length or p.def.rise() != 0.0:
						errors.append("Unexpected district route %s at seed %d" % [p.def.id, seed_id])
				elif ChunkGenerator.route_len(p.def) != 12.0 or p.def.rise() != 0.0:
					errors.append("Unequal fork lanes at seed %d" % seed_id)
			elif p.def.is_fork():
				if gap < 1 or gap > 3:
					errors.append("Fork gap %d at seed %d" % [gap, seed_id])
				else:
					gaps[gap] += 1
				gap = 0
			else:
				gap += 1
				if p.def.id in NEW_ROOMS:
					visits[p.def.id] = visits.get(p.def.id, 0) + 1
		if gap > 3:
			errors.append("Overlong tail at seed %d" % seed_id)
	for id in NEW_ROOMS:
		if not visits.has(id):
			errors.append("Never selected: " + id)
	# Push-only rooms cannot appear on the legacy forked chain. Prove actual placement
	# with the current straight generator, keeping coverage of every registered id.
	var push_played := {}
	for seed_id in range(1, 101):
		var push := preload("res://game/world/gen/push_route.gd").new(seed_id, lib)
		if not push.generate_chunks(60):
			errors.append("Push dead end at seed %d" % seed_id)
			break
		for p: ChunkGenerator.Placed in push.placed:
			push_played[p.def.id] = true
		if seen.keys().all(func(id): return played.has(id) or push_played.has(id)):
			break
	for id in seen:
		if not played.has(id) and not push_played.has(id):
			errors.append("Unreachable in both forked and Push layouts: " + id)
	if openings.size() < 6 or turns.size() < 2 or gaps[1] <= 100:
		errors.append("Not enough opening variety, lateral turns or early repeat choices")
	print("SW DISTRICTS previews=", examples, " trips=", trips)
	print("SW OPENING ids=", openings.keys(), " turns=", turns, " played=", played.size())
	print("SW LONGROOMS ", "PASS" if errors.is_empty() else errors.slice(0, 8), " variants=", seen.size(), " visits=", visits, " gaps=", gaps)
	get_tree().quit(int(not errors.is_empty()))

## Inspect actual connected edges rather than relying on generator weights or the order of the library.
func _check_trips(g: ChunkGenerator) -> void:
	if g.frontier.type != ConnectorDef.DOOR:
		errors.append("Seed %d exposed an unfinished outside trip" % g.seed_)
	for edge in g.edges:
		var a := (g.placed[edge.a] as ChunkGenerator.Placed).def
		var b := (g.placed[edge.b] as ChunkGenerator.Placed).def
		var ok := true
		if a.biome == &"street" or b.biome == &"street":
			ok = (b.id == &"loading_dock" and a.is_merge()) \
				or (a.id == &"loading_dock" and b.id in [&"street_segment", &"street_courtyard", &"switchyard", &"tram_depot", &"signal_tower"]) \
				or (a.id in [&"street_segment", &"street_courtyard", &"switchyard", &"tram_depot", &"signal_tower"] and b.id == &"street_gate") \
				or (a.id == &"street_gate" and b.is_fork())
		elif a.biome == &"rooftop" or b.biome == &"rooftop":
			ok = (b.id == &"roof_access" and a.is_merge()) \
				or (a.id == &"roof_access" and b.id in [&"rooftop_run_a", &"rooftop_run_b", &"roof_helipad"]) \
				or (a.id in [&"rooftop_run_a", &"rooftop_run_b", &"roof_helipad"] and b.id == &"roof_descent") \
				or (a.id == &"roof_descent" and b.is_fork())
		elif a.id == &"shaft_up" or b.id == &"shaft_top":
			ok = a.id == &"shaft_up" and b.id == &"shaft_top"
		if not ok:
			errors.append("Seed %d has a broken transition from %s to %s" % [g.seed_, a.id, b.id])
