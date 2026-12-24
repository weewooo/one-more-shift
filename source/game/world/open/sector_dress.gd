extends RefCounted
## Core dressing of a sector canvas, everything that is not a lot: paved roads with sidewalks and markings, rail lines,
## street lamps, street trees, parked cars, and the wild fill (pines, undergrowth, boulders) of forest and quarry ground.
## Static functions only, called from SectorCanvas._layout() on a worker thread. Deterministic: only c.rng and plan hashes.

const ForestMesh := preload("res://game/world/chunks/forest_mesh.gd")
const SwVehicle := preload("res://game/world/chunks/sw_vehicle.gd")

const PINES := 3
const PINE_H: Array[float] = [9.0, 12.0, 15.0]
const PINE_W: Array[float] = [2.7, 3.3, 3.9]
const CAR_MATS: Array[StringName] = [&"car_a", &"car_b", &"car_c", &"paint_white", &"trim"]

static var pine_meshes: Array = []

static func warm() -> void:
	if not pine_meshes.is_empty():
		return
	SwVehicle.available()
	for k in PINES:
		var tmp := ChunkLvl.new()
		tmp._solid = StaticBody3D.new()
		tmp._wall = StaticBody3D.new()
		var fm := ForestMesh.new(tmp)
		fm.rng.seed = 9100 + k
		fm.pine(Vector3.ZERO, PINE_H[k], PINE_W[k])
		fm.finish()
		var am := ArrayMesh.new()
		for key in tmp._meshes:
			var e: Dictionary = tmp._meshes[key]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = e["v"]
			arr[Mesh.ARRAY_NORMAL] = e["n"]
			arr[Mesh.ARRAY_INDEX] = e["i"]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(key))
		pine_meshes.append(am)
		tmp._solid.free()
		tmp._wall.free()
		tmp.free()

## One MultiMesh per pine variant.
static func pines(c: SectorCanvas, list: Array) -> void:
	if list.is_empty():
		return
	var groups: Array = []
	for k in PINES:
		groups.append([])
	for e: Array in list:
		(groups[e[1]] as Array).append(e[0])
	for k in PINES:
		var xfs: Array = groups[k]
		if xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pine_meshes[k]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Pines%d" % k
		mi.multimesh = mm
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		c.add_child(mi)

# ---- roads -------------------------------------------------------------------------------------------------------------------
static func _yaw(dir: Vector3) -> float:
	return atan2(dir.x, dir.z)

## True if the sector-local point lies on the carriageway of another road line than `line`.
static func on_other_road(c: SectorCanvas, p: Vector3, key: int, grow := 0.0) -> bool:
	for r: Dictionary in c.roads:
		if r.key == key:
			continue
		var q := WorldPlan._seg_closest(p.x, p.z, r.a, r.b)
		if Vector2(p.x, p.z).distance_to(q) < float(r.width) * 0.5 + grow:
			return true
	return false

static func sidewalk(kind: StringName) -> float:
	return 2.2 if kind == &"arterial" else (1.5 if kind == &"street" else 0.0)

## Paved roads only exist in flat sectors (y = 0). Dirt tracks are painted into the terrain colours.
static func roads(c: SectorCanvas) -> void:
	if not c.flat:
		return
	for r: Dictionary in c.roads:
		var a: Vector3 = r.a
		var b: Vector3 = r.b
		var d := b - a
		var length := d.length()
		if length < 0.05:
			continue
		var dir := d / length
		var side := Vector3(dir.z, 0, -dir.x)
		var basis := Basis(Vector3.UP, _yaw(dir))
		var mid := (a + b) * 0.5
		var w: float = r.width
		if r.kind == &"rail":
			_rail(c, r, a, dir, side, basis, length)
			continue
		c.vboxc(mid + Vector3(0, 0.01, 0), Vector3(w, 0.02, length + 0.6), &"asphalt", basis)
		c.vcyl(Vector3(a.x, 0.0, a.z), w * 0.5, 0.02, &"asphalt", 18)
		var sw := sidewalk(r.kind)
		var steps := maxi(1, ceili(length / 4.0))
		for s: float in [-1.0, 1.0]:
			var from := -1
			for k in steps + 1:
				var blocked := k == steps
				if not blocked:
					var p := a + dir * ((k + 0.5) * length / steps) + side * (s * (w * 0.5 - sw * 0.5))
					blocked = on_other_road(c, p, r.key, 0.3)
				if not blocked and from < 0:
					from = k
				elif blocked and from >= 0:
					var p0 := a + dir * (from * length / steps)
					var p1 := a + dir * (k * length / steps)
					var run := p0.distance_to(p1)
					c.vboxc((p0 + p1) * 0.5 + side * (s * (w * 0.5 - sw * 0.5)) + Vector3(0, 0.016, 0), Vector3(sw, 0.032, run + 0.3), &"concrete", basis)
					c.vboxc((p0 + p1) * 0.5 + side * (s * (w * 0.5 - sw - 0.08)) + Vector3(0, 0.018, 0), Vector3(0.16, 0.036, run + 0.3), &"concrete_dark", basis)
					from = -1
		if r.kind == &"arterial":
			var n := int(length / 6.0)
			for k in n:
				var p := a + dir * ((k + 0.5) * length / maxi(n, 1))
				if not on_other_road(c, p, r.key, 1.0):
					c.vboxc(p + Vector3(0, 0.024, 0), Vector3(0.16, 0.012, 2.6), &"paint_white", basis)

static func _rail(c: SectorCanvas, r: Dictionary, a: Vector3, dir: Vector3, side: Vector3, basis: Basis, length: float) -> void:
	var mid := a + dir * (length * 0.5)
	c.vboxc(mid + Vector3(0, 0.02, 0), Vector3(float(r.width), 0.04, length + 0.3), &"roof_gravel", basis)
	var n := maxi(1, int(length / 1.25))
	for k in n:
		var p := a + dir * ((k + 0.5) * length / n)
		if not on_other_road(c, p, r.key, 0.0):
			c.vboxc(p + Vector3(0, 0.07, 0), Vector3(2.5, 0.08, 0.26), &"wood", basis)
	for s: float in [-0.72, 0.72]:
		c.vboxc(mid + side * s + Vector3(0, 0.15, 0), Vector3(0.07, 0.11, length + 0.1), &"steel", basis)

# ---- fill between lots ---------------------------------------------------------------------------------------------------------
static func _in_lot(c: SectorCanvas, x: float, z: float, grow: float) -> bool:
	for l: Dictionary in c.lots:
		if (l.rect as Rect2).grow(grow).has_point(Vector2(x, z)):
			return true
	return false

## Blend weights at a sector-local point: [w city .. w quarry, road clearance].
static func _weights(c: SectorCanvas, x: float, z: float) -> PackedFloat32Array:
	if c._info.size() == 1:
		var out := PackedFloat32Array([0, 0, 0, 0, 0, 1])
		out[c._info[0]] = 1.0
		return out
	var n := c._n + 1
	var g: PackedFloat32Array = c._info[clampi(roundi(z / c._step), 0, c._n) * n + clampi(roundi(x / c._step), 0, c._n)]
	return PackedFloat32Array([g[2], g[3], g[4], g[5], g[6], g[1]])

static func lamp(c: SectorCanvas, base: Vector3, toward: Vector3, lit := true) -> void:
	c.colbox(base, Vector3(0.22, 7.6, 0.22))
	c.vbox(base, Vector3(0.36, 0.5, 0.36), &"trim")
	c.vbar(base + Vector3(0, 0.5, 0), base + Vector3(0, 7.6, 0), 0.16, &"steel")
	var tip := base + Vector3(0, 7.9, 0) + toward * 2.0
	c.vbar(base + Vector3(0, 7.5, 0), tip, 0.1, &"steel")
	c.vboxc(tip + toward * 0.25, Vector3(0.34, 0.14, 0.34) + toward.abs() * 0.5, &"steel")
	c.vboxc(tip + toward * 0.25 - Vector3(0, 0.09, 0), Vector3(0.26, 0.05, 0.26) + toward.abs() * 0.42, &"lamp_warm" if lit else &"glass_dark")

## Parked car as cover: body and cabin collision, cover points on both long sides.
static func car(c: SectorCanvas, p: Vector3, yaw: float, mat: StringName) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), p)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(xf.translated_local(Vector3(0, 0.45, 0)), Vector3(1.9, 0.9, 4.4), false)
	c._prop_cols[c._cols.size()] = true
	c._col_xf(xf.translated_local(Vector3(0, 1.2, -0.2)), Vector3(1.7, 0.7, 2.3), false)
	DressLvl.car_at(c, p, yaw, mat)
	c._covers.append(xf * Vector3(1.8, 0, 0))
	c._covers.append(xf * Vector3(-1.8, 0, 0))

static func fill(c: SectorCanvas) -> void:
	_street_furniture(c)
	_roadside(c)
	_wild(c)

static func _street_furniture(c: SectorCanvas) -> void:
	if not c.flat:
		return
	var ox := c.cx * WorldPlan.SECTOR
	var oz := c.cz * WorldPlan.SECTOR
	for r: Dictionary in c.roads:
		if r.kind == &"rail":
			continue
		var a: Vector3 = r.a
		var b: Vector3 = r.b
		var d := b - a
		if d.length() < 12.0:
			continue
		var dir := d.normalized()
		var side := Vector3(dir.z, 0, -dir.x)
		var w: float = r.width
		# One hash per piece, from its world position: both ends of a road agree without knowing each other.
		var h := c.plan.hi(roundi(ox + a.x), roundi(oz + a.z), 601 + int(r.axis))
		var s := 1.0 if h % 2 == 0 else -1.0
		var mid := (a + b) * 0.5
		var lamp_at := a + dir * 3.0 + side * (s * (w * 0.5 - 0.45))
		if not on_other_road(c, lamp_at, r.key, 1.5) and not on_other_road(c, lamp_at - side * (s * 2.0), r.key, 1.0):
			lamp(c, lamp_at, -side * s, (h >> 3) % 4 != 0)
		var wt := _weights(c, mid.x, mid.z)
		var city := wt[WorldPlan.CITY]
		if r.kind == &"arterial" and city > 0.5 and (h >> 5) % 3 != 0:
			var tree_at := mid + side * (-s * (w * 0.5 + 0.8))
			if not _in_lot(c, tree_at.x, tree_at.z, 0.5) and not on_other_road(c, tree_at, r.key, 2.0):
				c.vbox(tree_at, Vector3(1.5, 0.03, 1.5), &"earth_dark")
				c.tree(tree_at, 5.0 + ((h >> 8) % 10) * 0.22)
		var park := 0.45 if city > 0.5 else 0.22
		if float((h >> 12) % 100) / 100.0 < park:
			var lane := w * 0.5 - sidewalk(r.kind) - 1.25
			var car_at := mid + dir * 3.0 + side * (-s * lane)
			if not on_other_road(c, car_at, r.key, 6.0):
				var mat: StringName = CAR_MATS[(h >> 20) % CAR_MATS.size()]
				car(c, car_at, _yaw(dir) + (PI if s > 0.0 else 0.0), mat)

## Forest and quarry ground outside lots and roads: pines in groves with clearings between them (never an even
## sprinkle), undergrowth under the groves, boulders and scree in the open. 5 m jittered cells.
static func _wild(c: SectorCanvas) -> void:
	if c._info.size() == 1 and c._info[0] < WorldPlan.FOREST:
		return
	var cell := 5.0
	var n := int(WorldPlan.SECTOR / cell)
	var rng := c.rng
	var ox := c.cx * WorldPlan.SECTOR
	var oz := c.cz * WorldPlan.SECTOR
	for iz in n:
		for ix in n:
			var x := (ix + rng.randf_range(0.12, 0.88)) * cell
			var z := (iz + rng.randf_range(0.12, 0.88)) * cell
			var roll := rng.randf()
			var size := rng.randf()
			var wt := _weights(c, x, z)
			var wf := wt[WorldPlan.FOREST]
			var wq := wt[WorldPlan.QUARRY]
			if wf + wq < 0.05 or wt[5] < 0.999 or _in_lot(c, x, z, 1.2):
				continue
			if c.plan.road_distance(c.cx, c.cz, x, z) < 1.6:
				continue
			# grove field: thick stands, thin fringes, open glades
			var grove := smoothstep(0.3, 0.52, c.plan.vnoise(ox + x, oz + z, 44.0, 61) * 0.75 + c.plan.vnoise(ox + x, oz + z, 17.0, 62) * 0.25)
			var p := c.on_ground(x, z)
			if roll < wf * grove * 0.85:
				c.pine(p, lerpf(9.0, 17.0, size))
				if size > 0.55:
					c.forest().ferns(p + Vector3(1.1, 0, 0.4), 0.7)
			elif roll < wf * (grove * 0.85 + 0.07):
				c.shrub(p, 0.8 + size * 0.7)
				c.forest().ferns(p + Vector3(0.9, 0, -0.6), 0.6)
			elif roll < wf * (grove * 0.85 + 0.1) + wq * 0.08:
				# Each sector bakes its own navigation: a rock across the border would stand unseen in the neighbour's ways.
				if minf(x, z) < 2.6 or maxf(x, z) > WorldPlan.SECTOR - 2.6:
					continue
				c.forest().boulder(p - Vector3(0, 0.1, 0), Vector3(lerpf(0.7, 1.9, size), lerpf(0.5, 1.5, size), lerpf(0.7, 1.7, 1.0 - size)), wf > wq)
			elif roll < wf * (grove * 0.85 + 0.1) + wq * 0.14:
				c.forest().boulder(p, Vector3(0.3, 0.1, 0.3) * (0.6 + size), false)

# ---- roadside: something to use or look at every few steps along every road ----------------------------------------------------
## Log pile: three trunks, low cover.
static func logs(c: SectorCanvas, p: Vector3, along_x: bool) -> void:
	var size := Vector3(3.4, 0.9, 1.3) if along_x else Vector3(1.3, 0.9, 3.4)
	c.cover_col(p, size)
	var axis := Basis(Vector3.FORWARD, PI * 0.5) if along_x else Basis(Vector3.RIGHT, PI * 0.5)
	var side := Vector3(0, 0, 0.32) if along_x else Vector3(0.32, 0, 0)
	var half := (Vector3(1.7, 0, 0) if along_x else Vector3(0, 0, 1.7))
	for k: Array in [[-1.0, 0.3], [1.0, 0.3], [0.0, 0.82]]:
		c.vcyl(p + side * float(k[0]) + Vector3(0, k[1], 0) - half, 0.3, 3.4, &"wood", 8, axis)

## Power pole with a crossarm: a hook point 9 m up, the swing line along a road.
static func pole(c: SectorCanvas, p: Vector3, across: Vector3) -> void:
	c.colbox(p, Vector3(0.26, 9.6, 0.26))
	c.vcyl(p, 0.15, 9.6, &"wood", 6, Basis.IDENTITY, 0.11)
	c.vbar(p + Vector3(0, 9.0, 0) - across * 1.3, p + Vector3(0, 9.0, 0) + across * 1.3, 0.14, &"trim")
	for s: float in [-1.1, 0.0, 1.1]:
		c.vcyl(p + Vector3(0, 9.07, 0) + across * s, 0.07, 0.22, &"steel_light", 6)
	c.anchor(p + Vector3(0, 8.8, 0) + across * 1.2)
	c.anchor(p + Vector3(0, 8.8, 0) - across * 1.2)

## Market stall / work shelter: a roof on four posts over a counter (cover), 3 x 2 m.
static func stall(c: SectorCanvas, p: Vector3, along_x: bool, mat: StringName = &"panel_green") -> void:
	var size := Vector3(3.0, 1.0, 0.8) if along_x else Vector3(0.8, 1.0, 3.0)
	c.cover(p, size, &"wood")
	var ext := Vector3(1.6, 0, 1.1) if along_x else Vector3(1.1, 0, 1.6)
	for q in 4:
		var corner := p + Vector3(ext.x * (1.0 if q % 2 == 0 else -1.0), 0, ext.z * (1.0 if q < 2 else -1.0))
		c.vbar(corner, corner + Vector3(0, 2.5, 0), 0.08, &"trim")
	c.vbox(p + Vector3(0, 2.5, 0), Vector3(ext.x * 2.0 + 0.4, 0.1, ext.z * 2.0 + 0.4), mat)

static func _roadside(c: SectorCanvas) -> void:
	var ox := c.cx * WorldPlan.SECTOR
	var oz := c.cz * WorldPlan.SECTOR
	for r: Dictionary in c.roads:
		if r.kind == &"rail":
			continue
		var a: Vector3 = r.a
		var b: Vector3 = r.b
		var d := b - a
		var length := Vector2(d.x, d.z).length()
		if length < 8.0:
			continue
		var dir := Vector3(d.x, 0, d.z).normalized()
		var side := Vector3(dir.z, 0, -dir.x)
		var along_x := absf(dir.x) > absf(dir.z)
		var w: float = r.width
		var wide := not c.flat
		var steps := int(length / 9.0)
		for k in steps:
			var h := c.plan.hi(roundi(ox + a.x) * 7 + k, roundi(oz + a.z), 641 + int(r.axis))
			var s := 1.0 if (h >> 1) % 2 == 0 else -1.0
			var out := w * 0.5 + (2.6 if wide else 0.95)
			var p2 := a + dir * ((k + 0.5) * length / steps) + side * (s * out)
			if p2.x < 2.0 or p2.z < 2.0 or p2.x > 78.0 or p2.z > 78.0 or _in_lot(c, p2.x, p2.z, 1.0 if wide else 0.7) or on_other_road(c, p2, r.key, 2.5):
				continue
			var p := c.on_ground(p2.x, p2.z)
			var wt := _weights(c, p.x, p.z)
			var pick := (h >> 4) % 8
			if wt[WorldPlan.FOREST] + wt[WorldPlan.QUARRY] > 0.5:
				match pick:
					0, 1:
						logs(c, p, along_x)
					2:
						pole(c, p, side)
					3:
						c.forest().boulder(p - Vector3(0, 0.1, 0), Vector3(1.3, 1.0, 1.1), wt[WorldPlan.FOREST] > 0.5)
						c.forest().ferns(p + dir * 1.6, 0.7)
					4:
						c.cover(p, Vector3(1.2, 1.1, 1.2), &"packing_board")
						c.barrel(p + dir * 1.4)
					5:
						car(c, p + side * (s * 0.6), _yaw(dir) + 0.25 * s, CAR_MATS[(h >> 9) % CAR_MATS.size()])
					6:
						c.shrub(p, 1.1)
						c.shrub(p + dir * 1.5 + side * 0.4, 0.8)
						c.forest().ferns(p - dir * 1.2, 0.8)
					_:
						c.pine(p, 9.0 + ((h >> 9) % 6))
			elif wide or c.flat and wt[WorldPlan.CITY] < 0.5:
				match pick:
					0, 1:
						c.cover_col(p, Vector3(1.2, 1.1, 1.2))
						ChunkDress.cargo_block(c, p, 1, 1, 1, h % 97)
					2:
						pole(c, p, side)
					3:
						c.cover(p, Vector3(2.2, 0.5, 0.5) if along_x else Vector3(0.5, 0.5, 2.2), &"concrete")
					4:
						c.vcyl(p + Vector3(0, 0.55, 0) - (Vector3(0.4, 0, 0) if not along_x else Vector3(0, 0, 0.4)), 0.55, 0.8, &"wood", 10,
							Basis(Vector3.RIGHT, PI * 0.5) if along_x else Basis(Vector3.FORWARD, PI * 0.5))
						c.cover_col(p, Vector3(1.1, 1.1, 1.1))
					5:
						c.barrel(p)
					_:
						c.cover(p, Vector3(1.0, 1.25, 1.0), &"panel_blue" if pick == 6 else &"panel_sand")
						c.vbox(p + Vector3(0, 1.25, 0), Vector3(1.08, 0.06, 1.08), &"trim")
			else:
				match pick:
					0, 1:
						c.tree(p, 5.2 + ((h >> 9) % 8) * 0.25)
					2:
						c.cover(p, Vector3(2.0, 0.5, 0.5) if along_x else Vector3(0.5, 0.5, 2.0), &"wood")
					3:
						c.cover(p, Vector3(1.0, 2.3, 1.0), &"panel_blue")
						c.vboxc(p + Vector3(0, 1.4, 0), Vector3(1.04, 1.1, 1.04), &"glass_dark")
						c.vbox(p + Vector3(0, 2.3, 0), Vector3(1.1, 0.08, 1.1), &"trim")
					4:
						c.cover(p, Vector3(1.6, 1.25, 0.9) if along_x else Vector3(0.9, 1.25, 1.6), &"paint_green")
						c.vbox(p + Vector3(0, 1.25, 0), Vector3(1.66, 0.07, 0.96) if along_x else Vector3(0.96, 0.07, 1.66), &"trim")
					5:
						c.shrub(p, 0.9)
						c.vbox(p, Vector3(1.4, 0.3, 1.4), &"concrete")
					6:
						c.cover(p, Vector3(0.9, 1.0, 0.9), &"concrete")
						c.vbox(p + Vector3(0, 1.0, 0), Vector3(0.7, 0.25, 0.7), &"trim")
					_:
						if (h >> 12) % 3 == 0:
							c.barrel(p)
						else:
							c.shrub(p, 0.8)
