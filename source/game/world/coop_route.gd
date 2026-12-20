extends RefCounted
## Both peers shuffle the same deck. No global RNG state or solo encounter spawner.
# First portal leads to town. Its twin leads to the forest. The second choice
# continues the selected lane or crosses to its counterpart on the other side.
const CROSSING := [&"railway_fork", &"shop_street", &"walkup_block", &"pine_trail", &"ranger_outpost"]
const DISTRICTS := [
	[&"bunker_exchange", &"garage_deck", &"warehouse_hall", &"freight_terminal"],
	[&"switchyard", &"street_courtyard", &"street_segment"],
	[&"atrium_garden", &"atrium_hall", &"works_crossing"],
	[&"factory_floor", &"pumphouse", &"turbine_hall"],
	[&"tram_depot", &"signal_tower", &"street_gate", &"loading_dock"],
	[&"drydock", &"press_foundry", &"pumping_station", &"water_treatment"],
	CROSSING,
	[&"dispatch_sorter", &"dispatch_control"],
	[&"warehouse_fork", &"factory_fork"],
	[&"garage_climb", &"atrium_rise", &"atrium_sink"],
]
const IDS := DISTRICTS[0] + DISTRICTS[1] + DISTRICTS[2] + DISTRICTS[3] + DISTRICTS[4] + DISTRICTS[5] + CROSSING + DISTRICTS[7] + DISTRICTS[8] + DISTRICTS[9]
const BRANCH_OFFSET := 6
const Seal := preload("res://game/world/chunks/route_seal.gd")

static func room_id(seed_value: int, stage: int, branch := 0, mode_key := "", mode_data := {}) -> StringName:
	if mode_key == "custom":
		if not ChunkGenerator.valid_route(mode_data):
			return &""
		for room in mode_data.rooms:
			if not IDS.has(StringName(room)):
				return &""
		# Both doors advance the authored itinerary. Resume two different
		# previews after the last stop without immediately repeating it.
		if stage >= 1 and stage <= 3:
			return StringName(mode_data.rooms[stage - 1])
		seed_value = int(mode_data.seed)
		var last := StringName(mode_data.rooms[2])
		var start := 1
		while start <= 3 and last in [_draw(seed_value, start, 0), _draw(seed_value, start, 1)]:
			start += 1
		stage = start + stage - 4
	elif mode_key == "daily":
		seed_value = int(mode_data.get("seed", seed_value))
	return _draw(seed_value, stage, branch)

static func _draw(seed_value: int, stage: int, branch: int) -> StringName:
	var primary := _card(seed_value, stage)
	if branch == 0:
		return primary
	match primary:
		&"shop_street": return &"pine_trail"
		&"walkup_block": return &"ranger_outpost"
		&"pine_trail": return &"shop_street"
		&"ranger_outpost": return &"walkup_block"
	var alternate := _card(seed_value, stage + BRANCH_OFFSET)
	# Enter the fork from the main route only, where both signed destinations
	# correspond to the next pair of cards. An alternate can visit the flats.
	return &"walkup_block" if alternate == &"railway_fork" else alternate

static func _card(seed_value: int, stage: int) -> StringName:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var first := rng.randi_range(0, DISTRICTS.size() - 1)
	var cycle := (stage - 1) / IDS.size()
	var index := (stage - 1) % IDS.size()
	# Keep adjacent streets and industrial rooms together, reshuffle each circuit.
	rng.seed = seed_value + cycle
	for k in DISTRICTS.size():
		var district: Array = DISTRICTS[(first + k) % DISTRICTS.size()].duplicate()
		if index >= district.size():
			index -= district.size()
			continue
		if district == CROSSING:
			return district[index]
		for i in range(district.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: StringName = district[j]
			district[j] = district[i]
			district[i] = tmp
		return district[index]
	return IDS[0]

## Choose ground-level cache sites near the entrance. Test the approach as
## well as the destination, so an upper guard or a sealed side room cannot
## strand the team's supplies. Both peers use identical authored collision.
static func _loot_sites(chunk: ChunkBase, spawn: Vector3) -> Array[Vector3]:
	var sites: Array[Vector3] = []
	for depth in [2.4, 5.2, 7.8, 1.0, 3.8, 6.5]:
		for x in [-1.25, 1.25, 0.0, -2.6, 2.6, -4.0, 4.0]:
			var candidate := spawn + Vector3(x, 0, -depth)
			var y := chunk._floor_y(candidate)
			if is_nan(y):
				continue
			candidate.y = y
			var valid := true
			for other in sites:
				if other.distance_squared_to(candidate) < 4.0:
					valid = false
					break
			if not valid:
				continue
			var steps := ceili(spawn.distance_to(candidate) / 0.65)
			for step in range(steps, 0, -1):
				if not chunk._marker_ok(spawn.lerp(candidate, float(step) / steps)):
					valid = false
					break
			if valid:
				sites.append(candidate)
				if sites.size() == 4:
					return sites
	# Tight corridors may only fit a line of caches. Snap the remaining sites
	# to the nearest supported ground and retain a distinct interaction centre.
	for depth in range(3, 14):
		for x in [-1.0, 1.0, 0.0, -3.0, 3.0]:
			var p: Variant = chunk._valid_near(spawn + Vector3(x, 0, -depth), 1.2)
			if p == null:
				continue
			if sites.all(func(other: Vector3) -> bool: return other.distance_to(p) >= 1.5):
				sites.append(p)
				if sites.size() == 4:
					return sites
	return sites

## A destructible screen near the supply line. Both ends need headroom
## and a supported firing position 1.5 m back toward the entrance.
static func _panel_site(chunk: ChunkBase, spawn: Vector3, loot: Array[Vector3]) -> Vector3:
	for depth in [3.8, 5.2, 2.5, 6.0, 3.0, 7.0]:
		for x in [0.0, 2.5, -2.5, 4.0, -4.0]:
			var foot := spawn + Vector3(x, 0, -depth)
			var y := chunk._floor_y(foot)
			if is_nan(y):
				continue
			foot.y = y
			if loot.any(func(item: Vector3) -> bool: return absf(item.z - foot.z) < 0.72 and absf(item.x - foot.x) < 1.55):
				continue
			if not chunk._marker_ok(foot + Vector3.BACK * 1.5) or not chunk._marker_ok(foot):
				continue
			if chunk._marker_ok(foot + Vector3.LEFT * 0.65) and chunk._marker_ok(foot + Vector3.RIGHT * 0.65):
				return foot + Vector3.UP * 1.1
	return Vector3.INF

## Optional side cover. Keep the centre, glass approach, cache prompts and
## authored patrol starts clear. A tight hall keeps just its glass screen.
static func _rack_site(chunk: ChunkBase, spawn: Vector3, panel: Vector3, loot: Array[Vector3], posts: Array[Vector3]) -> Vector3:
	for depth in [6.8, 4.1, 5.5, 8.3, 3.2]:
		for x in [4.6, -4.6, 3.2, -3.2, 6.2, -6.2]:
			var foot := spawn + Vector3(x, 0, -depth)
			if foot.distance_squared_to(panel) < 12.25:
				continue
			if loot.any(func(p: Vector3) -> bool: return p.distance_squared_to(foot) < 5.76):
				continue
			if posts.any(func(p: Vector3) -> bool: return p.distance_squared_to(foot) < 9.0):
				continue
			var y := chunk._floor_y(foot)
			if is_nan(y) or absf(y - spawn.y) > 0.3:
				continue
			foot.y = y
			if not chunk._marker_ok(foot) or not chunk._marker_ok(foot + Vector3.BACK * 1.5):
				continue
			var supported := true
			for side: float in [-0.62, 0.62]:
				var edge := foot + Vector3.RIGHT * side
				if not chunk._marker_ok(edge) or absf(chunk._floor_y(edge) - y) > 0.12:
					supported = false
					break
			if supported:
				return foot + Vector3.UP * 0.8
	return Vector3.INF

static func build(room: Node3D, seed_value: int, stage: int, branch := 0, mode_key := "", mode_data := {}) -> Dictionary:
	ChunkMats.warm()
	var id: StringName = room_id(seed_value, stage, branch, mode_key, mode_data)
	if id == &"":
		return {}
	var result := _try_build(room, id)
	# Never advertise a timed daily or a saved stop and silently substitute
	# a different one if the local build is missing a room.
	if not result.is_empty() or mode_key in ["custom", "daily"]:
		return result
	# Bounded recovery. Keep the old room intact until a replacement is ready.
	# Exclude both adjoining previews as well as the actual hall on the floor.
	var old := room.get_node_or_null("CoopRoom") as ChunkBase
	var skip := [id, room_id(seed_value, stage, 1 - branch),
		room_id(seed_value, stage + 1), room_id(seed_value, stage + 1, 1)]
	if old != null:
		skip.append(old.chunk_id)
	for candidate in IDS:
		if candidate in skip:
			continue
		result = _try_build(room, candidate)
		if not result.is_empty():
			push_warning("Co-op substituted %s for unavailable room %s" % [candidate, id])
			return result
	push_error("No usable co-op room for stage %d" % stage)
	return {}

static func _try_build(room: Node3D, id: StringName) -> Dictionary:
	var path := ChunkLibrary.scene_path(id)
	if not ResourceLoader.exists(path):
		return {}
	var chunk := ChunkLibrary.build_node(load(path) as PackedScene)
	if chunk == null:
		return {}
	if chunk.chunk_id != id or chunk._ent.is_empty():
		chunk.free()
		return {}
	# Resolve both player starts against the entrance level. In drydock the
	# basin is 3.6 m lower, so never cast down to an arbitrary lower floor.
	var spawn := (chunk._ent[0] as ConnectorDef).pos + Vector3(0, 0.1, -2)
	for side: float in [-0.7, 0.7]:
		var foot := spawn + Vector3.RIGHT * side
		if not chunk._marker_ok(foot) or absf(chunk._floor_y(foot) - spawn.y) > 0.35:
			chunk.free()
			return {}
	var loot := _loot_sites(chunk, spawn)
	if loot.size() != 4:
		chunk.free()
		return {}
	var panel := _panel_site(chunk, spawn, loot)
	if not panel.is_finite():
		chunk.free()
		return {}
	# The loading dock finishes on a shallow weighbridge ramp.
	var main := chunk._ext[0] as ConnectorDef
	var end := main.pos - main.facing * 2.0
	var landing: Variant = chunk._valid_near(end, 1.2)
	var back := spawn + Vector3.BACK * 1.2
	if not chunk._marker_ok(back):
		back = spawn
	if landing == null or not chunk._marker_ok(back) or back.distance_to(landing) <= 4.95:
		chunk.free()
		return {}
	var goal: Vector3 = landing
	# Reuse real exits, including right-angle doors and split-level landings.
	# Leave the entrance as a fallback only for maps with one forward route.
	var fork := false
	for index in range(1, chunk._ext.size()):
		var gate := chunk._ext[index] as ConnectorDef
		var point: Variant = chunk._valid_near(gate.pos - gate.facing * 2.0, 1.2)
		if point is Vector3 and goal.distance_to(point) > 7.5 and spawn.distance_to(point) > 4.0:
			back = point
			fork = true
			break
	var posts: Array[Vector3] = []
	# Start each fight with a high guard and a ground guard. Keep the entrance
	# clear, including the slot beside the garage entry and the far shutter.
	for role in [&"elevated", &"ground", &"flank", &"ground", &"elevated", &"ground", &"flank", &"ground", &"ground"]:
		for slot in chunk._slots:
			var p: Vector3 = slot.pos
			if slot.role != role or p.z > -10 or p.distance_to(goal) < 3 or posts.has(p) or not chunk._marker_ok(p):
				continue
			if fork and p.distance_to(back) < 3.0:
				continue
			if posts.any(func(other: Vector3) -> bool: return other.distance_squared_to(p) < 1.0):
				continue
			posts.append(p)
			break
		if posts.size() == 4:
			break
	if posts.size() < 4:
		# Short, elevated or tightly furnished branches can lose a designed
		# marker. Require actual floor support, a clear body and both exits.
		var floor_y := spawn.y - 0.1
		for dz in [13, 16, 11, 19, 22, 24]:
			for dx in [-4, 4, 0, -6, 6, 2, -2]:
				var foot := Vector3(spawn.x + dx, floor_y, -dz)
				if foot.distance_to(goal) < 3 or foot.distance_to(back) < 3 or not chunk._marker_ok(foot):
					continue
				if posts.all(func(other: Vector3) -> bool: return other.distance_squared_to(foot) >= 4.0):
					posts.append(foot)
					if posts.size() == 4:
						break
			if posts.size() == 4:
				break
	if posts.size() != 4:
		chunk.free()
		return {}
	var rack := _rack_site(chunk, spawn, panel, loot, posts)
	chunk.name = "CoopRoom"
	for port: ConnectorDef in chunk._ent + chunk._ext:
		var seal := Seal.new()
		chunk.add_child(seal)
		seal.setup(port)
		var size := Vector3(16, 6, 0.25) if port.type == ConnectorDef.STREET else Vector3(ChunkBase.DOOR_W, ChunkBase.DOOR_H, 0.25)
		if absf(port.facing.x) > 0.5:
			size = Vector3(size.z, size.y, size.x)
		chunk.colbox(port.pos + port.facing * 0.125, size)
	FallGuard.add_clip_box(chunk, chunk.bounds)
	# The room is still outside the scene tree when its extra props mount.
	chunk.set_meta(&"coop_room", true)
	chunk._dyn_specs = chunk._dyn_specs.filter(func(spec: Dictionary) -> bool: return spec.kind == &"light")
	chunk.build_dynamic()
	# A layout can also add interactive nodes through _build_extra_dynamic,
	# outside the filtered spec list. Those do not have a network state.
	for item in chunk._dyn.get_children():
		if not (item is Light3D or item is Label3D):
			chunk.free()
			return {}
	# Build first so a failed load cannot leave players without a floor.
	for old in room.get_children():
		if old is FallGuard:
			old.kill_y = chunk.bounds.position.y - 3.0
			old._safe = spawn
			old._has_safe = true
			old._void_t = 0.0
			old._fall_t = 0.0
		elif old.name == &"PlayerSpawn":
			old.position = spawn
		elif not (old is WorldEnvironment or old is DirectionalLight3D):
			room.remove_child(old)
			if room.is_inside_tree():
				old.queue_free()
			else:
				old.free()
	room.add_child(chunk)
	return {"id": String(id), "spawn": spawn, "posts": posts, "exit": goal, "alt_exit": back, "fork": fork, "loot": loot, "panels": [panel], "rack": rack}
