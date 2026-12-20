extends RefCounted
## Both peers shuffle the same deck. No global RNG state or solo encounter spawner.
const IDS := [&"bunker_exchange", &"garage_deck", &"switchyard", &"atrium_garden", &"factory_floor", &"warehouse_hall"]
const Seal := preload("res://game/world/chunks/route_seal.gd")

static func room_id(seed_value: int, stage: int) -> StringName:
	var order := IDS.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: StringName = order[j]
		order[j] = order[i]
		order[i] = tmp
	# Rotate each new deck by two. Its opening can never be the previous final room.
	var cycle := (stage - 1) / order.size()
	return order[(stage - 1 + cycle * 2) % order.size()]

static func build(room: Node3D, seed_value: int, stage: int) -> Dictionary:
	ChunkMats.warm()
	var id: StringName = room_id(seed_value, stage)
	var chunk := ChunkLibrary.build_node(load(ChunkLibrary.scene_path(id)) as PackedScene)
	if chunk == null:
		push_error("Cannot build cooperative room %s" % id)
		return {}
	var spawn := Vector3(0, 0.1, -2)
	var goal := (chunk._ext[0] as ConnectorDef).pos + Vector3.BACK * 2.0
	var posts: Array[Vector3] = []
	# Start each fight with a high guard and a ground guard. Keep the entrance
	# clear, including the slot beside the garage entry and the far shutter.
	for role in [&"elevated", &"ground", &"flank", &"ground", &"elevated"]:
		for slot in chunk._slots:
			var p: Vector3 = slot.pos
			if slot.role != role or p.z > -10 or p.distance_to(goal) < 3 or posts.has(p):
				continue
			posts.append(p)
			break
		if posts.size() == 4:
			break
	if posts.size() != 4:
		chunk.free()
		push_error("Missing guard posts in %s" % id)
		return {}
	chunk.name = "CoopRoom"
	for port: ConnectorDef in chunk._ent + chunk._ext:
		var seal := Seal.new()
		chunk.add_child(seal)
		seal.setup(port)
		var size := Vector3(16, 6, 0.25) if port.type == ConnectorDef.STREET else Vector3(ChunkBase.DOOR_W, ChunkBase.DOOR_H, 0.25)
		chunk.colbox(port.pos + port.facing * 0.125, size)
	FallGuard.add_clip_box(chunk, chunk.bounds)
	chunk._dyn_specs = chunk._dyn_specs.filter(func(spec: Dictionary) -> bool: return spec.kind == &"light")
	chunk.build_dynamic()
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
	return {"id": String(id), "spawn": spawn, "posts": posts, "exit": goal}
