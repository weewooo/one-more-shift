extends Node3D
## Collision-hole scan (headless) for every chunk in ChunkLibrary, plus connector seams across generated layouts.
## 1) Ghost floors: every walkable-looking visual triangle (normal.y > 0.7, area > MIN_AREA, not skyline) is sampled on a grid;
##    a down ray from just above each sample must hit collision within GHOST_TOL. Misses = player sinks / falls through.
## 2) Seams: for SEEDS layouts, every edge's connector is probed (3 x 3 points across door width and depth); each must have floor.
## Writes a report to user://floor_holes.txt. godot --headless --path . res://tests/smoke_floor_holes.tscn

const MIN_AREA := 0.6
const MIN_WIDTH := 0.3
const GHOST_TOL := 0.35
const STEP := 0.7
const SEEDS := 40
const MAX_REPORT := 12

var fails: Array = []
var report: Array = []

func _ready() -> void:
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for def in ChunkLibrary.all():
		var n := (load(ChunkLibrary.scene_path(def.id)) as PackedScene).instantiate() as ChunkBase
		n.build_static()
		add_child(n)
		await get_tree().physics_frame
		await get_tree().physics_frame
		_scan_chunk(def.id, n, space)
		_scan_markers(def, n, space)
		remove_child(n)
		n.free()
	await _scan_seams(space)
	var f := FileAccess.open("user://floor_holes.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(report))
	for r in report:
		print(r)
	if fails.is_empty():
		print("FLOOR HOLES PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("FAIL " + m)
		print("FLOOR HOLES FAILED (%d)" % fails.size())
		get_node("/root/AudioDirector").quit_game(1)

func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.hit_back_faces = false
	return space.intersect_ray(q)

func _scan_chunk(id: StringName, n: ChunkBase, space: PhysicsDirectSpaceState3D) -> void:
	var mi := n.get_node_or_null("Mesh") as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	var misses: Array = []
	var decor: Array = []
	var samples := 0
	var am := mi.mesh as ArrayMesh
	for s in am.get_surface_count():
		var arr := am.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, ii.size(), 3):
			var a := v[ii[t]]
			var b := v[ii[t + 1]]
			var c := v[ii[t + 2]]
			var nrm := (b - a).cross(c - a)
			var area := nrm.length() * 0.5
			if area < MIN_AREA * 0.5:          # quads are two triangles
				continue
			var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
			if area * 2.0 / longest < MIN_WIDTH:   # thin strips (rails, trims, stringers) are not floors
				continue
			nrm = nrm.normalized()
			if absf(nrm.y) < 0.7:
				continue
			# Godot uses clockwise faces. Use authored normals to reject slab undersides.
			if normals[ii[t]].y < 0.7:
				continue
			var spots := _tri_samples(a, b, c)
			for p in spots:
				samples += 1
				var hit := _ray(space, n.to_global(p) + Vector3(0, 0.25, 0), n.to_global(p) - Vector3(0, GHOST_TOL, 0))
				if hit.is_empty() and not _covered_above(space, n.to_global(p)) and not _supported_near(space, n.to_global(p)):
					var share := area / spots.size()
					# Paint and soft ground that reaches over the connector plane lies on the neighbour's floor (see the seam scan).
					if p.x < n.bounds.position.x or p.x > n.bounds.end.x or p.z < n.bounds.position.z or p.z > n.bounds.end.z:
						continue
					var under := _ray(space, n.to_global(p), n.to_global(p) - Vector3(0, 40, 0))
					if under.is_empty():
						misses.append({"p": p, "m2": share})
					else:
						decor.append({"p": p, "m2": share, "flat": nrm.y})
	if not decor.is_empty():
		var parts: Array = []
		for k in _cluster(decor).slice(0, MAX_REPORT):
			parts.append("%s %.1f m2" % [k["c"], k["m2"]])
		report.append("%s: decor without collision above solid floor: %s" % [id, ", ".join(parts)])
	if not misses.is_empty():
		var by := _cluster(misses)
		var lines: Array = []
		for k in mini(by.size(), MAX_REPORT):
			lines.append("%s (%d pts)" % [by[k]["c"], by[k]["n"]])
		report.append("%s: %d/%d samples over a hole, clusters: %s" % [id, misses.size(), samples, ", ".join(lines)])
		fails.append("%s: %d walkable-looking visual samples with nothing below them" % [id, misses.size()])
	else:
		report.append("%s: ok (%d samples)" % [id, samples])

## Every spawn slot and cover point must stand on floor (within 0.5 m) with room for a 1.7 m capsule (enemies path there).
func _scan_markers(def: ChunkDef, n: ChunkBase, space: PhysicsDirectSpaceState3D) -> void:
	var pts: Array = []
	for s in def.spawn_slots:
		pts.append(["slot", s["pos"]])
	for c in def.cover_points:
		pts.append(["cover", c])
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	for e in pts:
		var p: Vector3 = n.to_global(e[1])
		var floor_hit := _ray(space, p + Vector3(0, 0.4, 0), p - Vector3(0, 0.5, 0))
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = 1
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.15 + 0.8, 0))
		var blocked := not space.intersect_shape(q, 1).is_empty()
		if floor_hit.is_empty() or blocked:
			fails.append("%s: %s %s %s" % [def.id, e[0], e[1], "no floor" if floor_hit.is_empty() else "inside geometry"])

## Sample sits inside another solid (e.g. a decal strip flush on a floor): skip if a short up-ray starts inside collision.
func _covered_above(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p + Vector3(0, 0.05, 0)
	q.collision_mask = 1
	return not space.intersect_point(q, 1).is_empty()

## Overhanging trims/caps a few cm past the collision edge still hold a 0.4 m capsule: probe 0.25 m around.
func _supported_near(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	for o in [Vector3(0.25, 0, 0), Vector3(-0.25, 0, 0), Vector3(0, 0, 0.25), Vector3(0, 0, -0.25)]:
		if not _ray(space, p + o + Vector3(0, 0.25, 0), p + o - Vector3(0, GHOST_TOL, 0)).is_empty():
			return true
	return false

func _tri_samples(a: Vector3, b: Vector3, c: Vector3) -> Array:
	var out: Array = []
	var lab := a.distance_to(b)
	var lac := a.distance_to(c)
	var nu := maxi(1, int(lab / STEP))
	var nv := maxi(1, int(lac / STEP))
	for i in nu + 1:
		for j in nv + 1:
			var u := (i + 0.5) / (nu + 1.0)
			var w := (j + 0.5) / (nv + 1.0)
			if u + w > 0.97:
				continue
			var p := a + (b - a) * u + (c - a) * w
			# pull samples 0.12 m inward from edges (shared edges of adjacent slabs are not holes)
			var cen := (a + b + c) / 3.0
			out.append(p + (cen - p).normalized() * minf(0.12, p.distance_to(cen)))
	return out

func _cluster(pts: Array) -> Array:
	var cl: Array = []
	for entry in pts:
		var p: Vector3 = entry["p"]
		var done := false
		for c in cl:
			if (c["c"] as Vector3).distance_to(p) < 2.5:
				c["n"] += 1
				c["m2"] += entry["m2"]
				done = true
				break
		if not done:
			cl.append({"c": Vector3(snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)), "n": 1, "m2": entry["m2"]})
	cl.sort_custom(func(x, y) -> bool: return x["m2"] > y["m2"])
	return cl

# ---------------------------------------------------------------------------------------------------------------- seams
func _scan_seams(space: PhysicsDirectSpaceState3D) -> void:
	var bad := 0
	var checked := 0
	var scenes := {}
	for s in SEEDS:
		var gen := ChunkGenerator.new(1000 + s * 7919)
		gen.ensure_depth(10)
		var holder := Node3D.new()
		add_child(holder)
		for p in gen.placed:
			var pl := p as ChunkGenerator.Placed
			if not scenes.has(pl.def.id):
				scenes[pl.def.id] = load(ChunkLibrary.scene_path(pl.def.id))
			var n := (scenes[pl.def.id] as PackedScene).instantiate() as ChunkBase
			n.build_static()
			n.transform = pl.xform()
			holder.add_child(n)
		await get_tree().physics_frame
		await get_tree().physics_frame
		for e in gen.edges:
			var a := gen.placed[e["a"]] as ChunkGenerator.Placed
			var ex: Dictionary = a.exit_world(e["a_exit"])
			var fwd: Vector3 = ex["facing"]
			var side := fwd.cross(Vector3.UP).normalized()
			for dw in [-1.1, 0.0, 1.1]:
				for dd in [-0.6, 0.0, 0.6]:
					var p: Vector3 = ex["pos"] + side * dw + fwd * dd
					checked += 1
					if _ray(space, p + Vector3(0, 1.0, 0), p - Vector3(0, 1.2, 0)).is_empty():
						bad += 1
						if bad <= MAX_REPORT:
							report.append("seam hole seed %d: %s -> %s at %s (side %.1f, depth %.1f, facing %s)" % [gen.seed_, a.def.id, (gen.placed[e["b"]] as ChunkGenerator.Placed).def.id, p, dw, dd, fwd])
		remove_child(holder)
		holder.free()
	report.append("seams: %d/%d probes without floor over %d seeds" % [bad, checked, SEEDS])
	if bad > 0:
		fails.append("%d seam probes without floor" % bad)
