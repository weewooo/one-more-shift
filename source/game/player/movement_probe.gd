class_name MovementProbe
extends RefCounted
## Physics-space queries for wallrun and mantle/vault. Static, take a direct space state so a test scene can drive them.

const WORLD_MASK := 1

static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	return space.intersect_ray(q)

static func _is_wallrun(col: Object) -> bool:
	return col is Node and (col as Node).is_in_group(&"wallrun")

## Nearest wallrun wall beside the body. `origin` is a point at chest height, `heading` the horizontal travel direction.
## Returns {} or {normal, collider, side (+1 wall on the right of the heading, -1 left), point}.
static func find_wall(space: PhysicsDirectSpaceState3D, origin: Vector3, heading: Vector3, radius: float, t: MovementTuning) -> Dictionary:
	var h := Vector3(heading.x, 0.0, heading.z)
	if h.length() < 0.01:
		return {}
	h = h.normalized()
	var right := h.cross(Vector3.UP)
	var best := {}
	var best_d := 1e9
	for side in [1.0, -1.0]:
		# a perpendicular ray plus one angled slightly forward: catches walls approached at a shallow angle
		for fwd in [0.0, 0.5]:
			var dir: Vector3 = (right * side + h * fwd).normalized()
			var hit := _ray(space, origin, origin + dir * (radius + t.wallrun_reach))
			if hit.is_empty() or not _is_wallrun(hit["collider"]):
				continue
			var d := origin.distance_to(hit["position"])
			if d < best_d:
				best_d = d
				best = {"normal": hit["normal"], "collider": hit["collider"], "side": side, "point": hit["position"]}
	return best

## Re-probe a known wall (during the run): ray into the wall along -normal.
static func probe_wall(space: PhysicsDirectSpaceState3D, origin: Vector3, normal: Vector3, radius: float, t: MovementTuning) -> Dictionary:
	var n := Vector3(normal.x, 0.0, normal.z).normalized()
	var hit := _ray(space, origin, origin - n * (radius + t.wallrun_reach + 0.25))
	if hit.is_empty() or not _is_wallrun(hit["collider"]) or absf(hit["normal"].y) > 0.25:
		return {}
	return {"normal": hit["normal"], "collider": hit["collider"], "point": hit["position"]}

## Ledge ahead. `feet` = player feet position, `fwd` horizontal facing. Returns {} or
## {end: feet position on top of the ledge, height, kind (MovementMath.Ledge), normal}.
static func find_ledge(space: PhysicsDirectSpaceState3D, feet: Vector3, fwd: Vector3, radius: float, t: MovementTuning) -> Dictionary:
	var f := Vector3(fwd.x, 0.0, fwd.z)
	if f.length() < 0.01:
		return {}
	f = f.normalized()
	var reach := t.mantle_reach
	# 1. ledge face: horizontal ray at several heights below the max
	var face := {}
	for hh in [0.35, 0.9, 1.45, 1.8]:
		var o := Vector3(feet.x, feet.y + hh, feet.z)
		var hit := _ray(space, o, o + f * reach)
		if not hit.is_empty() and absf(hit["normal"].y) < 0.5:
			face = hit
			break
	if face.is_empty():
		return {}
	# 2. top surface just behind the face
	var wall_p: Vector3 = face["position"]
	var land_xz := wall_p + f * (radius + 0.12)
	var top_probe := feet.y + t.mantle_max_height + 0.12
	var down := _ray(space, Vector3(land_xz.x, top_probe, land_xz.z), Vector3(land_xz.x, feet.y - 0.2, land_xz.z))
	if down.is_empty() or down["normal"].y < 0.7:
		return {}
	var top_y: float = down["position"].y
	var height := top_y - feet.y
	var kind := MovementMath.classify_ledge(height, t)
	if kind == MovementMath.Ledge.NONE:
		return {}
	# the face must reach up to the top (no free-floating shelf above a wide gap)
	var chk_o := Vector3(feet.x, top_y - 0.08, feet.z)
	if _ray(space, chk_o, chk_o + f * reach).is_empty():
		return {}
	# 3. room to stand on top
	var end := Vector3(land_xz.x, top_y + 0.02, land_xz.z)
	var shape := CapsuleShape3D.new()
	shape.radius = radius * 0.95
	shape.height = t.stand_height - 0.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = WORLD_MASK
	q.transform = Transform3D(Basis.IDENTITY, end + Vector3(0.0, 0.06 + shape.height * 0.5, 0.0))
	if not space.intersect_shape(q, 1).is_empty():
		return {}
	return {"end": end, "height": height, "kind": kind, "normal": face["normal"]}
