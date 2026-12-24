extends RefCounted
## Level design contract (vertical-routes pass), headless and synchronous (no NavigationServer sync needed):
## on each chunk's baked navmesh, the primary entry's region is connected to every exit, every other entry and every spawn slot.
## Chunks tagged "hub" must reach >= 3 distinct walkable levels (2 m bands) from the entry.
## Connectivity = polygons sharing an edge (two vertex indices) in the baked mesh; a point maps to the nearest polygon below it.

const PROBE_IN := 1.2       ## m inside the chunk from a connector
const SNAP_XZ := 0.9        ## max horizontal distance from a target to its polygon
const SNAP_Y := 0.9

func run() -> Array:
	var f: Array = []
	ChunkMats.warm()
	ChunkLibrary.bake_all_nav()
	for d in ChunkLibrary.all():
		f.append_array(check_def(d as ChunkDef))
	return f

static func _inside(c: ConnectorDef) -> Vector3:
	return c.pos - c.facing * PROBE_IN

## {comp: PackedInt32Array per polygon, polys: Array[PackedVector3Array]}
static func components(nm: NavigationMesh) -> Dictionary:
	var verts := nm.get_vertices()
	var n := nm.get_polygon_count()
	var parent := PackedInt32Array()
	parent.resize(n)
	for i in n:
		parent[i] = i
	var edge_owner := {}
	var polys: Array = []
	for i in n:
		var idx := nm.get_polygon(i)
		var pts := PackedVector3Array()
		for k in idx.size():
			pts.append(verts[idx[k]])
			var a := idx[k]
			var b := idx[(k + 1) % idx.size()]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if edge_owner.has(key):
				_union(parent, i, edge_owner[key])
			else:
				edge_owner[key] = i
		polys.append(pts)
	# baked meshes can split shared edges at different vertices: also join polygons whose vertices coincide (merge tolerance)
	var by_pos := {}
	for i in n:
		for p in polys[i]:
			var key := Vector3i(roundi(p.x * 10), roundi(p.y * 10), roundi(p.z * 10))
			if by_pos.has(key):
				_union(parent, i, by_pos[key])
			else:
				by_pos[key] = i
	var comp := PackedInt32Array()
	comp.resize(n)
	for i in n:
		comp[i] = _find(parent, i)
	return {"comp": comp, "polys": polys}

static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i

static func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[ra] = rb

## Index of the polygon under/near p (closest by xz inside, then by height), -1 if none within the snap limits.
static func poly_at(data: Dictionary, p: Vector3) -> int:
	var best := -1
	var best_d := INF
	var polys: Array = data["polys"]
	for i in polys.size():
		var pts: PackedVector3Array = polys[i]
		var pd := _dist_xz(pts, p)
		if pd > SNAP_XZ:
			continue
		var y := 0.0
		for q in pts:
			y += q.y
		y /= pts.size()
		var dy := absf(y - p.y)
		if dy > SNAP_Y + 0.5:
			continue
		var score := pd + dy
		if score < best_d:
			best_d = score
			best = i
	return best

static func _dist_xz(pts: PackedVector3Array, p: Vector3) -> float:
	var poly := PackedVector2Array()
	for q in pts:
		poly.append(Vector2(q.x, q.z))
	var p2 := Vector2(p.x, p.z)
	if Geometry2D.is_point_in_polygon(p2, poly):
		return 0.0
	var d := INF
	for k in poly.size():
		var c := Geometry2D.get_closest_point_to_segment(p2, poly[k], poly[(k + 1) % poly.size()])
		d = minf(d, c.distance_to(p2))
	return d

## Metres of the lane that no body can pass. Cover stands in the open on purpose, so the way may bend by up to 1 m per metre
## inside the band x0..x1, but it never ends.
static func lane_breaks(room: ChunkBase, x0: float, x1: float, z0: int, z1: int) -> Array:
	var out := []
	var reach := []
	for z in range(z0, z1 - 1, -1):
		var free := []
		var x := x0
		while x <= x1 + 0.01:
			var ok := true
			for dx: float in [-0.35, 0.0, 0.35]:
				ok = ok and room._solid_at(Vector3(x + dx, -0.1, z)) and room._column_free(Vector3(x + dx, 0, z), 0.2, 1.8)
			if ok and (reach.is_empty() or reach.any(func(r: float) -> bool: return absf(r - x) <= 1.0)):
				free.append(x)
			x += 0.25
		if free.is_empty():
			out.append(z)
		reach = free
	return out

static func check_def(def: ChunkDef) -> Array:
	var f: Array = []
	if def.nav_mesh == null:
		ChunkLibrary.bake_nav(def)
	var data := components(def.nav_mesh)
	var comp: PackedInt32Array = data["comp"]
	var from: Vector3 = _inside(def.entries[0]) if not def.entries.is_empty() else def.spawn_slots[0]["pos"]
	var fp := poly_at(data, from)
	if fp < 0:
		return ["%s: no navmesh at the entry %s" % [def.id, from]]
	var targets: Array = []
	for c in def.exits:
		targets.append({"p": _inside(c), "what": "exit %s" % (c as ConnectorDef).pos})
	for c in def.entries.slice(1):
		targets.append({"p": _inside(c), "what": "entry %s" % (c as ConnectorDef).pos})
	# slots are enforced on the new vertical-route chunks ("hub", "vroute"); older chunks keep jump/grapple-only perches
	var strict := def.has_tag("hub") or def.has_tag("vroute")
	if strict:
		for s in def.spawn_slots:
			targets.append({"p": s["pos"], "what": "slot %s %s" % [s["role"], s["pos"]]})
	for t in targets:
		var tp := poly_at(data, t["p"])
		if tp < 0:
			f.append("%s: %s has no navmesh" % [def.id, t["what"]])
		elif comp[tp] != comp[fp]:
			f.append("%s: %s not connected to the entry" % [def.id, t["what"]])
	if def.has_tag("hub"):
		var levels := {}
		var pts: Array = []
		for s in def.spawn_slots:
			pts.append(s["pos"])
		for c in def.cover_points:
			pts.append(c)
		for p in pts:
			var tp := poly_at(data, p)
			if tp >= 0 and comp[tp] == comp[fp]:
				levels[int(round(p.y / 2.0))] = true
		if levels.size() < 3:
			f.append("%s: hub reaches only %d walkable levels (need 3)" % [def.id, levels.size()])
	return f
