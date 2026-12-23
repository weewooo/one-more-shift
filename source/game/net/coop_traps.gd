extends RefCounted
## Finds places for hazards in a finished co-op room: against a flat wall, near a guard post, clear of doors, supplies and
## the spawn. Only the host searches, the guest gets the finished list.

static var _bounds := {}

static func scene_of(kind: StringName) -> String:
	return "res://game/world/hazards/%s.tscn" % kind

## Local bounds of the drawn model, without building the hazard.
static func bounds_of(kind: StringName) -> AABB:
	if not _bounds.has(kind):
		var box := AABB()
		var scene := load(TrapHazard.MODEL % kind) as PackedScene
		if scene != null:
			var root := scene.instantiate()
			for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
				var xf := Transform3D.IDENTITY
				var at: Node = n
				while at is Node3D and at != root:
					xf = (at as Node3D).transform * xf
					at = at.get_parent()
				var part := xf * n.get_aabb()
				box = part if not box.has_volume() else box.merge(part)
			root.free()
		_bounds[kind] = box
	return _bounds[kind]

static func create(room: Node3D, item: Dictionary) -> TrapHazard:
	var scene := load(scene_of(item["kind"])) as PackedScene
	var trap := scene.instantiate() as TrapHazard if scene != null else null
	if trap == null:
		return null
	trap.replicated = true
	trap.set_meta(&"net_kind", item["kind"])
	trap.position = item["pos"]
	trap.rotation.y = item["yaw"]
	room.add_child(trap)
	return trap

static func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

static func layout(room: Node3D, route: Dictionary, posts: Array, seed_value: int, cfg: Resource) -> Array:
	var out: Array = []
	var chunk := room.get_node_or_null("CoopRoom") as Node3D
	if chunk == null or route.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var kinds: Array = cfg.trap_kinds.duplicate()
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = swap
	var keep: Array[Vector3] = [route.spawn, route.exit, route.alt_exit]
	keep.append_array(route.get("loot", []))
	keep.append_array(route.get("panels", []))
	var space := room.get_world_3d().direct_space_state
	var walls := _walls(space, posts, keep, rng, cfg)
	for kind: StringName in kinds:
		if out.size() >= cfg.traps_per_room:
			break
		for w: Array in walls:
			var item := _fit(space, kind, w[0], w[1])
			if item.is_empty():
				continue
			var at: Vector3 = item["pos"]
			if keep.any(func(p: Vector3) -> bool: return p.distance_to(at) < cfg.trap_exit_gap) \
					or posts.any(func(p: Vector3) -> bool: return p.distance_to(at) < cfg.trap_near) \
					or out.any(func(o: Dictionary) -> bool: return (o["pos"] as Vector3).distance_to(at) < cfg.trap_gap):
				continue
			out.append(item)
			break
	return out

## [point on the wall at floor height, wall normal], in random but repeatable order.
static func _walls(space: PhysicsDirectSpaceState3D, posts: Array, _keep: Array, rng: RandomNumberGenerator, cfg: Resource) -> Array:
	var out: Array = []
	for post: Vector3 in posts:
		for step in 5:
			# Not only straight from the post: the wall beside him counts as well.
			var from := post + Vector3.UP * 0.9
			if step > 0:
				var side := Vector3.RIGHT.rotated(Vector3.UP, step * PI * 0.5) * 2.4
				if not _ray(space, from, from + side * 1.15).is_empty():
					continue
				from += side
			for k in 12:
				var dir := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12.0)
				var hit := _ray(space, from, from + dir * cfg.trap_far)
				if hit.is_empty() or absf(hit["normal"].y) > 0.05 or not hit["collider"] is StaticBody3D:
					continue
				var n: Vector3 = hit["normal"]
				var ground := _ray(space, hit["position"] + n * 0.3, hit["position"] + n * 0.3 + Vector3.DOWN * 1.6)
				if ground.is_empty() or ground["normal"].y < 0.99:
					continue
				var p: Vector3 = hit["position"]
				p.y = ground["position"].y
				out.append([p, n])
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Array = out[i]
		out[i] = out[j]
		out[j] = swap
	return out.slice(0, 90)

static func _fit(space: PhysicsDirectSpaceState3D, kind: StringName, wall: Vector3, n: Vector3) -> Dictionary:
	var box := bounds_of(kind)
	if not box.has_volume():
		return {}
	var yaw := atan2(n.x, n.z)
	var basis := Basis(Vector3.UP, yaw)
	var pos := wall + n * (0.04 - box.position.z)
	var half := box.size * 0.5
	var mid := box.get_center()
	# The wall has to be flat behind the whole width, the floor level under all corners.
	for sx: float in [-1.0, 0.0, 1.0]:
		for h: float in [0.35, minf(1.5, box.size.y)]:
			var a := pos + basis * Vector3(mid.x + sx * half.x * 0.95, 0, box.end.z) + Vector3.UP * h
			var hit := _ray(space, a, a - n * (box.size.z + 0.25))
			if hit.is_empty() or (hit["normal"] as Vector3).dot(n) < 0.98 or absf(a.distance_to(hit["position"]) - box.size.z - 0.04) > 0.12:
				return {}
		for sz: float in [box.position.z + 0.1, box.end.z, box.end.z + 1.0]:
			var c := pos + basis * Vector3(mid.x + sx * half.x, 0.3, sz)
			var ground := _ray(space, c, c + Vector3.DOWN * 0.6)
			if ground.is_empty() or absf(ground["position"].y - wall.y) > 0.04:
				return {}
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(box.size.x + 0.1, maxf(0.5, box.size.y - 0.3), box.size.z + 1.0)
	query.shape = shape
	query.transform = Transform3D(basis, pos + basis * Vector3(mid.x, 0.2 + shape.size.y * 0.5, mid.z + 0.55))
	query.collision_mask = 1
	if not space.intersect_shape(query, 1).is_empty():
		return {}
	return {"kind": kind, "pos": pos, "yaw": yaw}
