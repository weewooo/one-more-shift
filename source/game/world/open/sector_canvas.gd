class_name SectorCanvas
extends ChunkLvl
## L1 static layer of one 80 m sector (docs/OPEN_WORLD.md). Local origin = sector min corner, y = world height.
## build_static() (inherited, worker-thread safe) lays out ground, roads, one recipe per lot and the core dressing between
## lots, then bakes the sector navmesh. Recipes draw with the inherited ChunkLvl / ChunkBase helpers plus the ones below.

const S := WorldPlan.SECTOR
const Registry := preload("res://game/world/open/recipes/registry.gd")
const Dress := preload("res://game/world/open/sector_dress.gd")
const Mast := preload("res://game/world/open/relay_mast.gd")
const ForestMesh := preload("res://game/world/chunks/forest_mesh.gd")
const GROUND := preload("res://game/world/open/ow_ground.gdshader")
const NAV_BORDER := 1.0
const CargoDrop := preload("res://game/world/hazards/cargo_drop.gd")
const BIN := 8.0

## Ground tint per district (city, industry, harbor, forest, quarry) and for worn ground.
const TINT: Array[Color] = [Color("788f8e"), Color("5f7878"), Color("738585"), Color("708354"), Color("79634d")]   # concrete_dark, concrete_wet, roof_gravel, moss, earth
## Names from docs/OPEN_WORLD.md -> hazard scenes that exist today.
const HAZARD_ALIAS := {&"fuse_cabinet": &"electric", &"hv_fence": &"live_wire", &"wall_fan": &"fan", &"drop_edge": &"void",
	&"scrap_roller": &"roller"}

var plan: WorldPlan
var cx := 0
var cz := 0
var rng := RandomNumberGenerator.new()
var lot := {}                          ## the lot being built (recipes get it as an argument too)
var flat := true                       ## ground is exactly y = 0 everywhere in the sector
var roads: Array = []
var lots: Array = []
var picks: Array = []                  ## recipe id per lot, &"" where nothing fits (signature, far field, QA)
var lot_cols: Array = []               ## [lot id, first collision index, end index] per built lot (QA: recipes stay inside)
var nav_mesh: NavigationMesh
var build_ms := 0.0
var prof := {}                         ## ms per build stage (ground, roads, lots, fill, finish, nav)
var signature := 0                     ## hash of everything built (same seed -> same value on any thread, in any order)
var skipped_hazards := PackedStringArray()

var _n := 20                           ## ground cells per side
var _step := 4.0
var _h := PackedFloat32Array()         ## (_n + 3)^2 heights incl. one ring outside the sector; empty when flat
var _info: Array = []                  ## (_n + 1)^2 ground_info rows of the visible grid (empty when one district fills a flat sector)
var _bins := {}                        ## Vector2i (8 m cell) -> PackedInt32Array of _cols indices
var _binned := 0
var _marker_root: Node3D
var _pines: Array = []                 ## [Transform3D, variant]
var _forest: ForestMesh
var _sig: Array = []

static var _warm := false
static var _warned := {}
static var _warn_lock := Mutex.new()

## Loads and pins everything the worker builds read (materials, models, prop library, plant and pine meshes).
## Call once on the main thread before the first build_static() on a worker.
static func warm() -> void:
	if _warm:
		return
	_warm = true
	ChunkMats.warm()
	ChunkBase.hold_resources()
	ChunkLvl.warm_hazards()
	PropLibrary.get_default().warm()
	PaintedMats.hold()
	Registry.warm()
	Dress.warm()

static func create(p: WorldPlan, sx: int, sz: int) -> SectorCanvas:
	var c := SectorCanvas.new()
	c.plan = p
	c.cx = sx
	c.cz = sz
	c.name = "Sector_%d_%d" % [sx, sz]
	return c

# ---- recipe API ------------------------------------------------------------------------------------------------------------
## Enemy post, feet on walkable ground. role: ground, elevated, flank, cover (EncounterPlan picks kinds by role).
func post(pos: Vector3, role: StringName = &"ground") -> void:
	slot(pos, role)

## Posts after validation (moved out of walls, snapped to the floor): [{pos, role}], sector-local.
func posts() -> Array:
	return _slots

## Ground height at a sector-local point (the height the collision uses).
func gy(x: float, z: float) -> float:
	if flat:
		return 0.0
	var fx := clampf(x / _step, -1.0, _n + 0.999)
	var fz := clampf(z / _step, -1.0, _n + 0.999)
	var ix := floori(fx)
	var iz := floori(fz)
	fx -= ix
	fz -= iz
	var w := _n + 3
	var o := (iz + 1) * w + ix + 1
	var h00 := _h[o]
	var h11 := _h[o + w + 1]
	if fx >= fz:
		var h10 := _h[o + 1]
		return h00 + (h10 - h00) * fx + (h11 - h10) * fz
	var h01 := _h[o + w]
	return h00 + (h01 - h00) * fz + (h11 - h01) * fx

## Point on the ground.
func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, gy(x, z), z)

## Pine with a trunk collider (h = height in m). Batched into one MultiMesh per sector.
func pine(p: Vector3, h := 11.0) -> void:
	var variant := rng.randi() % Dress.PINES
	var s := h / Dress.PINE_H[variant]
	_pines.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.92, 1.08), s)), p), variant])
	_col_xf(Transform3D(Basis.IDENTITY, p + Vector3(0, h * 0.4, 0)), Vector3(0.42, h * 0.8, 0.42), false)

## Rocks, cliffs and scree with exact collision (see forest_mesh.gd: boulder, cliff, patch, ferns).
func forest() -> ForestMesh:
	if _forest == null:
		_forest = ForestMesh.new(self)
		_forest.rng.seed = hash([plan.seed_, cx, cz, 31877])
	return _forest

## Faceted broadleaf tree (city, yards): trunk with collision, crown of two stacked facet shapes. h = total height.
func tree(p: Vector3, h := 5.5) -> void:
	var trunk := h * 0.42
	var r := h * 0.24
	var yaw := Basis(Vector3.UP, rng.randf() * TAU)
	vcyl(p, 0.2, trunk, &"earth_dark", 6, Basis.IDENTITY, 0.14)
	colbox(p, Vector3(0.36, trunk, 0.36))
	var dark := rng.randi() % 2 == 0
	var crown := h - trunk + 0.3
	var leaf: StringName = &"moss_dark" if dark else &"pine"
	vcyl(p + Vector3(0, trunk - 0.3, 0), r * 0.5, crown * 0.22, leaf, 8, yaw, r * 0.95)
	vcyl(p + Vector3(0, trunk - 0.3 + crown * 0.22, 0), r * 0.95, crown * 0.3, leaf, 8, yaw, r)
	vcyl(p + Vector3(0, trunk - 0.3 + crown * 0.52, 0), r, crown * 0.3, &"moss" if dark else &"moss_dark", 8, yaw, r * 0.7)
	vcyl(p + Vector3(0, trunk - 0.3 + crown * 0.82, 0), r * 0.7, crown * 0.18, &"moss" if dark else &"moss_dark", 8, yaw, r * 0.25)

## Faceted shrub: a low clump for planters, verges and undergrowth (visual only).
func shrub(p: Vector3, s := 1.0) -> void:
	var yaw := Basis(Vector3.UP, rng.randf() * TAU)
	vcyl(p, 0.8 * s, 0.42 * s, &"moss_dark", 7, yaw, 0.6 * s)
	vcyl(p + Vector3(0, 0.42 * s, 0), 0.6 * s, 0.3 * s, &"moss", 7, yaw, 0.18 * s)

## Environmental kill (docs/OPEN_WORLD.md names). An unknown kind is skipped with a debug warning until its scene exists.
func hazard_scene(kind: StringName, pos: Vector3, yaw := 0.0) -> void:
	kind = HAZARD_ALIAS.get(kind, kind)
	if kind == &"barrel":
		barrel(pos)
		return
	if kind == &"cargo":
		# Harbor recipes give the suspension point. CargoDrop mounts at floor level.
		var floor_point := on_ground(pos.x, pos.z)
		_dyn_specs.append({"kind": kind, "pos": floor_point, "ceiling": pos.y - floor_point.y})
		return
	if not HAZARD_SCENES.has(kind):
		skipped_hazards.append(String(kind))
		_warn_lock.lock()
		var first := not _warned.has(kind)
		_warned[kind] = true
		_warn_lock.unlock()
		if first and OS.is_debug_build():
			print("WARNING open world: hazard '%s' does not exist yet, skipped (reported once per kind)" % kind)
		return
	super(kind, pos, yaw)

# ---- layout ------------------------------------------------------------------------------------------------------------------
func _layout() -> void:
	var t0 := Time.get_ticks_usec()
	chunk_id = &"sector"
	variant = "%d_%d" % [cx, cz]
	rng.seed = hash([plan.seed_, cx, cz, 17])
	flat = plan.sector_flat(cx, cz)
	roads = plan.roads(cx, cz)
	lots = plan.lots(cx, cz)
	var span := _sample_ground()
	prof["sample"] = (Time.get_ticks_usec() - t0) / 1000.0
	set_bounds(0, S, span.x - 16.0, span.y + 90.0, 0, S)
	_build_ground()
	Dress.roads(self)
	prof["ground"] = (Time.get_ticks_usec() - t0) / 1000.0
	var taken := {}
	for l: Dictionary in lots:
		lot = l
		rng.seed = l.seed
		var first := _cols.size()
		if l.role == &"mast":
			Mast.build(self, l)
			picks.append(&"mast")
		else:
			var recipe := Registry.pick(plan, cx, cz, l, taken)
			picks.append(Registry.id_of(recipe) if recipe != null else &"")
			if recipe != null:
				taken[recipe] = true
				var tr := Time.get_ticks_usec()
				recipe.build(self, l)
				var rid := "r:" + String(Registry.id_of(recipe))
				prof[rid] = float(prof.get(rid, 0.0)) + (Time.get_ticks_usec() - tr) / 1000.0
		lot_cols.append([l.id, first, _cols.size()])
	lot = {}
	prof["lots"] = (Time.get_ticks_usec() - t0) / 1000.0
	rng.seed = hash([plan.seed_, cx, cz, 23])
	Dress.fill(self)
	if _forest != null:
		_forest.finish()
	Dress.pines(self, _pines)
	prof["fill"] = (Time.get_ticks_usec() - t0) / 1000.0

func build_static() -> void:
	if built:
		return
	var t0 := Time.get_ticks_usec()
	super()
	prof["finish"] = (Time.get_ticks_usec() - t0) / 1000.0
	_bake_nav()
	_sign()
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	prof["nav"] = build_ms - float(prof["finish"])

## Heights and blend weights of the ground grid. Returns (lowest, highest) ground.
func _sample_ground() -> Vector2:
	var ox := cx * S
	var oz := cz * S
	if flat:
		_n = 20
		_step = 4.0
		var first := plan.weights(ox + 40.0, oz + 40.0)
		var top := 0
		for k in range(1, 5):
			if first[k] > first[top]:
				top = k
		var uniform := first[top] > 0.999
		if uniform:
			for k in 25:
				if plan.weights(ox + (k % 5) * 20.0, oz + (k / 5) * 20.0)[top] < 0.999:
					uniform = false
					break
		if not uniform:
			for iz in _n + 1:
				for ix in _n + 1:
					var w := plan.weights(ox + ix * _step, oz + iz * _step)
					_info.append(PackedFloat32Array([0.0, 1.0, w[0], w[1], w[2], w[3], w[4]]))
		else:
			_info = [top]
		return Vector2.ZERO
	_n = 40
	_step = 2.0
	var lo := INF
	var hi := -INF
	for iz in range(-1, _n + 2):
		for ix in range(-1, _n + 2):
			var g := plan.ground_info(ox + ix * _step, oz + iz * _step)
			_h.append(g[0])
			lo = minf(lo, g[0])
			hi = maxf(hi, g[0])
			if ix >= 0 and iz >= 0 and ix <= _n and iz <= _n:
				_info.append(g)
	return Vector2(lo, hi)

## District tint of a ground vertex (palette colours, blended by the district weights).
static func tint(g: PackedFloat32Array) -> Color:
	var c := Color(0, 0, 0)
	for k in 5:
		c += TINT[k] * g[2 + k]
	c.a = 1.0
	return c

## Ground material of one mesh: shared shader, own origin (patterns are functions of generation space) and track mask.
static func ground_material(origin: Vector2, mask: Texture2D = null, span := 80.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GROUND
	m.set_shader_parameter(&"origin", origin)
	m.set_shader_parameter(&"mask_span", span)
	if mask != null:
		m.set_shader_parameter(&"road_mask", mask)
	return m

## Distance mask of the dirt tracks, 1 m per pixel: 0.5 on the edge of a track, 1 inside, 0 outside.
func _track_mask() -> Texture2D:
	if flat or roads.is_empty():
		return null
	var n := int(S)
	var px := PackedByteArray()
	px.resize(n * n)
	for r: Dictionary in roads:
		var a: Vector3 = r.a
		var b: Vector3 = r.b
		var half: float = r.width * 0.5 - 0.7          # the drawn track is a little narrower than the levelled strip
		var reach := half + 1.5
		for iz in range(maxi(0, floori(minf(a.z, b.z) - reach)), mini(n, ceili(maxf(a.z, b.z) + reach))):
			for ix in range(maxi(0, floori(minf(a.x, b.x) - reach)), mini(n, ceili(maxf(a.x, b.x) + reach))):
				var q := WorldPlan._seg_closest(ix + 0.5, iz + 0.5, a, b)
				var d := Vector2(ix + 0.5, iz + 0.5).distance_to(q)
				var v := int(clampf((reach - d) / 3.0, 0.0, 1.0) * 255.0)
				if v > px[iz * n + ix]:
					px[iz * n + ix] = v
	return ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_R8, px))

func _build_ground() -> void:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var ii := PackedInt32Array()
	if _info.size() == 1:
		for k in 4:
			v.append(Vector3(S if k == 1 or k == 2 else 0.0, 0, S if k >= 2 else 0.0))
			nn.append(Vector3.UP)
			col.append(TINT[_info[0]])
			uv.append(Vector2.ZERO)
		ii = PackedInt32Array([0, 2, 3, 0, 1, 2])
	elif flat:
		for iz in _n + 1:
			for ix in _n + 1:
				var g: PackedFloat32Array = _info[iz * (_n + 1) + ix]
				v.append(Vector3(ix * _step, 0.0, iz * _step))
				nn.append(Vector3.UP)
				col.append(tint(g))
				uv.append(Vector2(g[5], g[6]))
		for iz in _n:
			for ix in _n:
				var a := iz * (_n + 1) + ix
				ii.append_array(PackedInt32Array([a, a + _n + 2, a + _n + 1, a, a + 1, a + _n + 2]))
	else:
		# Hills are faceted: every triangle has its own normal, so each face takes one value of light.
		var w := _n + 3
		for iz in _n:
			for ix in _n:
				var o := (iz + 1) * w + ix + 1
				var p00 := Vector3(ix * _step, _h[o], iz * _step)
				var p10 := Vector3((ix + 1) * _step, _h[o + 1], iz * _step)
				var p01 := Vector3(ix * _step, _h[o + w], (iz + 1) * _step)
				var p11 := Vector3((ix + 1) * _step, _h[o + w + 1], (iz + 1) * _step)
				var i00 := iz * (_n + 1) + ix
				for tri: Array in [[p00, p11, p01, i00, i00 + _n + 2, i00 + _n + 1], [p00, p10, p11, i00, i00 + 1, i00 + _n + 2]]:
					var normal := ((tri[2] as Vector3) - (tri[0] as Vector3)).cross((tri[1] as Vector3) - (tri[0] as Vector3)).normalized()
					for k in 3:
						var g: PackedFloat32Array = _info[tri[3 + k]]
						ii.append(v.size())
						v.append(tri[k])
						nn.append(normal)
						col.append(tint(g))
						uv.append(Vector2(g[5], g[6]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ii
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, ground_material(Vector2(cx * S, cz * S), _track_mask()))
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_sig.append(hash(v))
	# Collision and navigation source reach one ring into the neighbours, with the neighbours' own heights: no seam, no ledge.
	var cs := CollisionShape3D.new()
	cs.name = "GroundCol"
	if flat:
		var slab := BoxShape3D.new()
		slab.size = Vector3(S + 1.0, 3.0, S + 1.0)
		cs.shape = slab
		cs.position = Vector3(S * 0.5, -1.5, S * 0.5)
		var m := 2.0
		for p: Vector3 in [Vector3(-m, 0, -m), Vector3(S + m, 0, S + m), Vector3(-m, 0, S + m), Vector3(-m, 0, -m), Vector3(S + m, 0, -m), Vector3(S + m, 0, S + m)]:
			_nav_v.append(p)
	else:
		var faces := PackedVector3Array()
		var w := _n + 3
		for iz in range(-1, _n + 1):
			for ix in range(-1, _n + 1):
				var o := (iz + 1) * w + ix + 1
				var p00 := Vector3(ix * _step, _h[o], iz * _step)
				var p10 := Vector3((ix + 1) * _step, _h[o + 1], iz * _step)
				var p01 := Vector3(ix * _step, _h[o + w], (iz + 1) * _step)
				var p11 := Vector3((ix + 1) * _step, _h[o + w + 1], (iz + 1) * _step)
				faces.append_array(PackedVector3Array([p00, p11, p01, p00, p10, p11]))
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		cs.shape = shape
		_nav_v.append_array(faces)
	_solid.add_child(cs)

# ---- fast solid queries (a sector holds far more collision boxes than a room) --------------------------------------------------
func _bin_cols() -> void:
	while _binned < _cols.size():
		var a := _col_aabb(_binned)
		for bz in range(floori(a.position.z / BIN), floori(a.end.z / BIN) + 1):
			for bx in range(floori(a.position.x / BIN), floori(a.end.x / BIN) + 1):
				var key := Vector2i(bx, bz)
				var list: PackedInt32Array = _bins.get(key, PackedInt32Array())
				list.append(_binned)
				_bins[key] = list
		_binned += 1

func _solid_at(p: Vector3) -> bool:
	if p.y <= gy(p.x, p.z):
		return true                     # the terrain is solid all the way down
	_bin_cols()
	var list = _bins.get(Vector2i(floori(p.x / BIN), floori(p.z / BIN)))
	if list == null:
		return false
	for i: int in list:
		var c: Array = _cols[i]
		var l: Vector3 = (c[0] as Transform3D) * p
		var h: Vector3 = c[1]
		if absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z:
			return true
	return false

func _near_cols(a: AABB) -> Dictionary:
	_bin_cols()
	var out := {}
	for bz in range(floori(a.position.z / BIN), floori(a.end.z / BIN) + 1):
		for bx in range(floori(a.position.x / BIN), floori(a.end.x / BIN) + 1):
			var list = _bins.get(Vector2i(bx, bz))
			if list != null:
				for i: int in list:
					out[i] = true
	return out

func _blockers(a: AABB, ignore: Array, tol := 0.1) -> Array:
	var out: Array = []
	for i: int in _near_cols(a):
		if _prop_cols.has(i) or ignore.has(i):
			continue
		if _pen(a, i) > tol:
			out.append(i)
	return out

func _envelope_cols(a: AABB) -> Array:
	var out: Array = []
	for i: int in _near_cols(a):
		var cb := _col_aabb(i)
		if _vmax((cb.size - a.size).abs()) < 0.6 and _vmax((cb.get_center() - a.get_center()).abs()) < 0.5:
			out.append(i)
	return out

# ---- build tail --------------------------------------------------------------------------------------------------------------
func _flush_mesh() -> void:
	for k in _meshes:
		_sig.append(hash([k, (_meshes[k]["v"] as PackedVector3Array).size(), hash(_meshes[k]["v"])]))
	super()

## Markers (posts, cover, anchors, hazards) join the tree only while the sector is in the 3 x 3 around the player.
func _markers() -> void:
	super()
	_marker_root = get_node("Markers")
	remove_child(_marker_root)

func set_markers(on: bool) -> void:
	if _marker_root == null or not is_instance_valid(_marker_root):
		return
	if on and _marker_root.get_parent() == null:
		add_child(_marker_root)
	elif not on and _marker_root.get_parent() == self:
		remove_child(_marker_root)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _marker_root != null and is_instance_valid(_marker_root) and _marker_root.get_parent() == null:
		_marker_root.free()

## Sector navmesh, baked from the collision geometry plus a border of ground. border_size clips the result to the
## sector square, so the polygon edges of two neighbours lie on the same line and the map connects them.
func _bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	nm.border_size = NAV_BORDER
	if not flat:
		# A diagonal capsule needs clearance on both sides of a simplified
		# contour. Keep one extra voxel between its path and hillside obstacles.
		nm.agent_radius = 0.75
		nm.detail_sample_distance = 4.0      # follow the terrain closely: two neighbours must agree on the border height
		nm.detail_sample_max_error = 0.4
	nm.filter_baking_aabb = AABB(Vector3(-NAV_BORDER, bounds.position.y, -NAV_BORDER), Vector3(S + 2.0 * NAV_BORDER, bounds.size.y, S + 2.0 * NAV_BORDER))
	var data := NavigationMeshSourceGeometryData3D.new()
	data.add_faces(_nav_v, Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(nm, data)
	nav_mesh = nm
	_nav_v = PackedVector3Array()

func _sign() -> void:
	var parts: Array = [_sig, picks, _cols.size(), _slots.size(), _hazards.size(), _dyn_specs.size(), _pines.size()]
	for c: Array in _cols:
		parts.append((c[0] as Transform3D).origin.snappedf(0.001))
		parts.append((c[1] as Vector3).snappedf(0.001))
	for s: Dictionary in _slots:
		parts.append((s.pos as Vector3).snappedf(0.001))
	for s: Dictionary in _dyn_specs:
		parts.append([s.kind, (s.pos as Vector3).snappedf(0.001)])
	signature = hash(parts)

# ---- interactive layer records (destroyed hazards stay destroyed when a sector comes back) -------------------------------------
var gone := {}                         ## dynamic spec index -> true, kept by the streamer per sector
var _spec_nodes := {}                  ## spec index -> node

func _build_spec(s: Dictionary) -> void:
	if gone.has(_dyn_i):
		return
	var before := _dyn.get_child_count()
	if s.kind == &"cargo":
		CargoDrop.mount(_dyn, s.pos, s.ceiling)
	else:
		super(s)
	if _dyn.get_child_count() > before and s.kind in [&"barrel", &"glass", &"hazard_scene", &"cargo"]:
		_spec_nodes[_dyn_i] = _dyn.get_child(before)

## Spec indices whose node was destroyed since it was built (barrel blown, glass broken and freed).
func take_gone() -> Dictionary:
	for i: int in _spec_nodes:
		var n = _spec_nodes[i]
		if not is_instance_valid(n) or (n as Node).is_queued_for_deletion() or (n as Node).get_parent() != _dyn:
			gone[i] = true
		elif n is BreakableGlass and (n as CollisionObject3D).collision_layer == 0:
			gone[i] = true              # a broken pane stays in the tree without collision
		elif n is CargoDrop and n.triggered:
			gone[i] = true
	_spec_nodes.clear()
	return gone

# ---- build tail, tuned for sector sizes ------------------------------------------------------------------------------------------
func _resolve_kits() -> void:
	var t0 := Time.get_ticks_usec()
	super()
	prof["kits+tops"] = (Time.get_ticks_usec() - t0) / 1000.0

## Rooms search up to 1.2 m around a bad cover point. A sector has hundreds (many on top of stacks, dropped anyway):
## keep the ones that are valid where they are.
func _fix_markers() -> void:
	var t0 := Time.get_ticks_usec()
	for s: Dictionary in _slots:
		var p = _valid_near(s["pos"])
		if p != null:
			s["pos"] = p
	var keep := PackedVector3Array()
	for cp: Vector3 in _covers:
		var fy := _floor_y(cp)
		if not is_nan(fy) and _marker_ok(Vector3(cp.x, fy, cp.z)):
			keep.append(Vector3(cp.x, fy, cp.z))
	_covers = keep
	prof["markers"] = (Time.get_ticks_usec() - t0) / 1000.0

## One pass over the nearby boxes instead of nine point samples (upright boxes: exact; tilted slabs: sampled as before).
func _held_at(p: Vector3) -> bool:
	if gy(p.x, p.z) >= p.y - 0.35:
		return true
	_bin_cols()
	var list = _bins.get(Vector2i(floori(p.x / BIN), floori(p.z / BIN)))
	if list == null:
		return false
	for i: int in list:
		var c: Array = _cols[i]
		var inv: Transform3D = c[0]
		var h: Vector3 = c[1]
		var l := inv * p
		if inv.basis.y.y > 0.999:
			if absf(l.x) <= h.x and absf(l.z) <= h.z and l.y - 0.35 <= h.y and l.y + 0.05 >= -h.y:
				return true
		else:
			for k in 5:
				var q := inv * (p + Vector3(0, 0.05 - k * 0.1, 0))
				if absf(q.x) <= h.x and absf(q.y) <= h.y and absf(q.z) <= h.z:
					return true
	return false

## Support slabs under visual tops are solid for bodies, so the navmesh must know them too.
func _add_support(cxf: Transform3D, csize: Vector3) -> void:
	super(cxf, csize)
	_nav_box(cxf, csize)
