extends Node3D
## Static room audit. Include in combined headless acceptance with Dummy audio. World-space probes use the standing player capsule.
const MAPS := preload("res://game/world/online_maps.gd")
const RANGE := preload("res://game/world/test_room.tscn")
const STEP := 0.75
var space: PhysicsDirectSpaceState3D
var shape := PhysicsShapeQueryParameters3D.new()
var room_id := ""
var ports: Array = []
var bounds: AABB
var guard: Node
var counts: Dictionary
var failures := 0
var checked := 0
var levels: Array[float] = []

func _ready() -> void:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	shape.collision_mask = 25
	ChunkMats.warm()
	await get_tree().physics_frame
	space = get_world_3d().direct_space_state
	for id in ChunkLibrary.IDS:
		var room := ChunkLibrary.build_node(load(ChunkLibrary.scene_path(id)))
		if room == null:
			printerr("BUILD_FAIL ", id)
			failures += 1
			continue
		add_child(room)
		room.build_dynamic()
		ports = room._ent + room._ext
		bounds = room.bounds
		await _audit(room, String(id))
	for i: int in [0] + MAPS.IDS.keys():
		var room := RANGE.instantiate() as Node3D
		add_child(room)
		if i != 0:
			MAPS.build(room, i)
		ports = []
		bounds = AABB(Vector3(-20, 0, -20), Vector3(40, 15, 40))
		await _audit(room, "online_" + str(MAPS.IDS.get(i, "training")))
	print("SHELL rooms=", checked, " hard_failures=", failures)
	AudioDirector.quit_game(int(failures > 0 or checked != ChunkLibrary.IDS.size() + 1 + MAPS.IDS.size()))

func _audit(room: Node3D, id: String) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	room_id = id
	counts = {}
	guard = room.get_node_or_null("Dynamic/SoftBoundary")
	levels = [0.0]
	if room is ChunkBase:
		var chunk := room as ChunkBase
		for i in chunk._cols.size():
			var slab := chunk._col_aabb(i)
			if slab.size.y <= 1.2 and minf(slab.size.x, slab.size.z) >= 2.0 and slab.end.y < bounds.end.y - 1.8:
				var level := snappedf(slab.end.y, 0.1)
				if level not in levels:
					levels.append(level)
		counts["alternatives"] = chunk._alts
		counts["spawn_slots"] = chunk._slots.size()
		counts["hazards"] = chunk._hazards.size()
	for port: ConnectorDef in ports:
		_door(port)
	if ports.is_empty():
		for z in [-15, 15]:
			if not _access(Vector3(0, 0, z), "SPAWN"):
				failures += 1
	for mesh: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.name.begins_with("Skyline") or not mesh.is_visible_in_tree():
			continue
		if mesh.mesh is ArrayMesh and mesh.name == &"Mesh":
			_batched(mesh)
		elif mesh.mesh is BoxMesh:
			_box(mesh.global_transform, mesh.mesh.size)
	for group: MultiMeshInstance3D in room.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := group.multimesh
		if mm != null and mm.mesh is BoxMesh:
			for i in mm.instance_count:
				_box(group.global_transform * mm.get_instance_transform(i), mm.mesh.size)
	_rim()
	print("ROOM ", room_id, " ", JSON.stringify(counts))
	checked += 1
	room.free()
	await get_tree().physics_frame

func _note(kind: String, p: Vector3, detail := "") -> void:
	counts[kind] = counts.get(kind, 0) + 1
	if counts[kind] <= 6:
		print(kind, " ", room_id, " ", p.snapped(Vector3.ONE * 0.01), " ", detail)

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 25)
	q.hit_from_inside = true
	q.exclude = shape.exclude
	return space.intersect_ray(q)

func _free(p: Vector3, travel := Vector3.ZERO) -> bool:
	shape.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.95)
	shape.motion = Vector3.ZERO
	if not space.intersect_shape(shape, 1).is_empty():
		return false
	if travel == Vector3.ZERO:
		return true
	shape.motion = travel
	var result := space.cast_motion(shape)
	return not result.is_empty() and result[0] >= 1.0

func _access(p: Vector3, label: String) -> bool:
	var floor_hit := _ray(p + Vector3.UP * 0.25, p - Vector3.UP * 0.36)
	if floor_hit.is_empty():
		_note(label + "_NO_FLOOR", p)
		return false
	if floor_hit.normal.y < 0.7 or not _free(floor_hit.position):
		_note(label + "_BLOCKED", p)
		return false
	return true

func _door(c: ConnectorDef) -> void:
	var side := c.facing.cross(Vector3.UP)
	var clear := 0
	var pane := _ray(c.pos + Vector3.UP - c.facing, c.pos + Vector3.UP + c.facing)
	var glass := pane.get("collider") is BreakableGlass
	var excluded: Array[RID] = []
	if glass:
		_note("GLASS", c.pos)
		excluded.append(pane.rid)
		shape.exclude = excluded
	var width := ConnectorDef.size_of(c.type).x
	var half_steps := floori((width * 0.5 - 0.4) / STEP)
	for lane in range(-half_steps, half_steps + 1):
		var x := lane * STEP
		var good := true
		for d: float in [0.1, 0.72, 1.25]:
			var p := c.pos - c.facing * d + side * x
			if not _access(p, "PORT"):
				good = false
		if good:
			clear += 1
	excluded.clear()
	shape.exclude = excluded
	counts["ports"] = counts.get("ports", 0) + 1
	if clear == 0:
		_note("PORT_CLOSED", c.pos, str(c.type))
		failures += 1

func _box(t: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	for normal: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var tangent := normal.cross(Vector3.UP)
		var a := t * (normal * h - tangent * h - Vector3.UP * h)
		_panel(a, t.basis * (tangent * size), t.basis * (Vector3.UP * size))
		_panel(a - t.basis * (normal * size), t.basis * (tangent * size), t.basis * (Vector3.UP * size))

func _batched(node: MeshInstance3D) -> void:
	# ChunkBase.append_box emits four vertices per face. Only inspect the matching index pattern.
	var t := node.global_transform
	var seen_faces := {}
	for s in node.mesh.get_surface_count():
		var a := node.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ii: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for k in range(0, ii.size() - 5, 3):
			var i := ii[k]
			if ii[k+1] != i+2 or ii[k+2] != i+1 or ii[k+3] != i or ii[k+4] != i+3 or ii[k+5] != i+2:
				continue
			var u := t.basis * (v[i+1] - v[i])
			var w := t.basis * (v[i+3] - v[i])
			# Equal ordered corners and winding across surfaces, including hidden
			# faces. Report candidates for visual review without failing traversal.
			if u.cross(w).length_squared() >= 0.0004:
				var key := Basis(v[i], v[i+1], v[i+3])
				if seen_faces.has(key):
					_note("COINCIDENT_FACE", t * v[i] + (u + w) * 0.5, "surfaces %s/%s" % [seen_faces[key], s])
				else:
					seen_faces[key] = s
			if absf(u.y) > 1.3:
				_panel(t * v[i], w, u)
			elif absf(w.y) > 1.3:
				_panel(t * v[i], u, w)

func _panel(a: Vector3, across: Vector3, rise: Vector3) -> void:
	if rise.y < 0.0:
		a += rise
		rise = -rise
	if rise.y < 1.3 or across.length() < 0.7 or absf(across.y) > 0.03 or rise.slide(Vector3.UP).length() > 0.03:
		return
	var normal := across.cross(Vector3.UP).normalized()
	var nx := ceili(across.length() / STEP)
	var ny := ceili(rise.y / 1.45)
	for x in nx:
		for y in ny:
			var p := a + across * ((x + 0.5) / nx) + rise * ((y + 0.5) / ny)
			if not bounds.grow(0.1).has_point(p):
				continue
			counts["wall"] = counts.get("wall", 0) + 1
			if not _ray(p - normal * 0.48, p + normal * 0.48).is_empty():
				continue
			for sign_: float in [-1, 1]:
				var offset := normal * sign_ * 0.65
				var floor_hit := _ray(p + offset, p + offset - Vector3.UP * 1.85)
				if floor_hit.is_empty() or floor_hit.normal.y < 0.85 or p.y - floor_hit.position.y < 0.28:
					continue
				var start: Vector3 = floor_hit.position
				if _free(start, -2.0 * offset):
					_note("PASS_WALL", p, "from %s size %.2fx%.2f" % [start, across.length(), rise.y])
					break

func _rim() -> void:
	for c: ConnectorDef in ports:
		if c.pos.y not in levels:
			levels.append(c.pos.y)
	for n: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]:
		var side := n.cross(Vector3.UP)
		var edge := bounds.get_center() + n * bounds.size * 0.5
		var length := absf(side.dot(bounds.size))
		var steps := ceili(length / STEP)
		for j in steps:
			var at := edge + side * length * ((j + 0.5) / steps - 0.5)
			for level: float in levels:
				at.y = level
				var port := false
				for c: ConnectorDef in ports:
					if c.facing == n and absf((c.pos - at).dot(n)) < 0.7 and absf(c.pos.y - level) < 0.5 and absf((c.pos - at).dot(side)) < ConnectorDef.size_of(c.type).x * 0.5 + 0.36:
						port = true
						break
				if port:
					continue
				counts["edges"] = counts.get("edges", 0) + 1
				var p := at - n * 0.95
				var ground := _ray(p + Vector3.UP * 0.22, p - Vector3.UP * 0.3)
				if ground.is_empty() or ground.normal.y < 0.7:
					continue
				if _free(ground.position, n * 1.5):
					_note("SOFT" if guard != null and guard.on_apron(p) else "OPEN", at)
