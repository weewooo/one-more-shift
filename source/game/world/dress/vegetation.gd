extends RefCounted
## Seeded vegetation placer for outdoor chunks (street, dock, roof). Visual only: grass, weeds, ferns, flowers, bushes, wall
## creepers and small trees are MultiMesh batches (no collision); only tree trunks get a thin collision box. Plants root at
## seams, wall bases, planters, rubble; they are never placed inside geometry or without floor under them, and callers pass
## keep-out rects (lanes, landing zones). Assets: assets/vegetation/<id>/<id>_1k.gltf (Poly Haven, CC0). Missing / not yet
## imported assets are skipped silently, so the chunks still build.
##
## Usage at the end of a chunk's _layout():
##   var v := Vegetation.new(self)
##   v.keep(Rect2(-3, -40, 6, 40))              # x, z, w, d (chunk space)
##   v.line(a, b, 20, 0.35, Vegetation.GROUND)  # tufts along a seam / wall base
##   v.patch(Rect2(x, z, w, d), y, 12, Vegetation.ROOF)
##   v.ring(c, 1.8, 8, Vegetation.GROUND)
##   v.creeper(base, normal, 3.0, 3.5)
##   v.planter(base, size)                      # collision planter + bushes
##   v.tree(base, 4.2)
##   v.finish()

const ROOT := "res://assets/vegetation/"
const CELL := 24.0
const FLAT := preload("res://game/world/dress/foliage_flat.gdshader")

## kind -> asset id, mesh indices inside the glTF (one mesh per variant), uniform scale range, tint, visibility range, shadows.
const KINDS := {
	&"grass": {"id": "grass_medium_02", "m": [2, 4], "s": Vector2(2.0, 3.4), "tint": Color(0.80, 0.85, 0.66), "range": 40.0, "shadow": false},
	&"weed": {"id": "shrub_03", "m": [0, 1], "s": Vector2(1.8, 3.0), "tint": Color(0.82, 0.84, 0.68), "range": 40.0, "shadow": false},
	&"fern": {"id": "fern_02", "m": [2, 3], "s": Vector2(1.0, 1.7), "tint": Color(0.78, 0.86, 0.68), "range": 45.0, "shadow": false},
	&"flower": {"id": "celandine_01", "m": [0, 1], "s": Vector2(2.4, 3.8), "tint": Color(0.92, 0.92, 0.82), "range": 30.0, "shadow": false},
	&"bush": {"id": "shrub_02", "m": [3, 1], "s": Vector2(0.5, 0.85), "tint": Color(0.74, 0.82, 0.64), "range": 70.0, "shadow": false},
	&"leaf": {"id": "fern_02", "m": [0, 1], "s": Vector2(1.4, 2.3), "tint": Color(0.66, 0.78, 0.58), "range": 55.0, "shadow": false},
	&"canopy": {"id": "shrub_02", "m": [0], "s": Vector2(1.5, 2.0), "tint": Color(0.70, 0.80, 0.62), "range": 110.0, "shadow": true},
}
const GROUND := {&"grass": 6.0, &"weed": 3.0, &"fern": 1.5, &"flower": 1.0}
const ROOF := {&"grass": 5.0, &"weed": 4.0, &"flower": 1.0}
const LUSH := {&"grass": 3.0, &"weed": 2.0, &"fern": 3.0, &"bush": 1.5, &"flower": 1.0}
const SHRUBBY := {&"bush": 3.0, &"fern": 2.0, &"grass": 2.0, &"flower": 1.0}

static var enabled := true       ## tests / low quality can switch the whole system off
static var density := 1.7        ## 0..1 multiplier on every count
static var _meshes := {}         ## asset id -> Array[Mesh] (empty = missing)

var c: ChunkBase
var rng := RandomNumberGenerator.new()
var _keep: Array = []            ## Rect2 in chunk x/z
var _batches := {}               ## "kind|variant|cx|cy|cz" -> Array[Transform3D]
var _planted := 0

func _init(chunk: ChunkBase) -> void:
	c = chunk
	rng.seed = hash(String(c.chunk_id) + c.variant) + 7331

## Keep-out rect (x, z, w, d) in chunk space: lanes, landing zones, door aprons.
func keep(r: Rect2) -> void:
	_keep.append(r)

func keep_circle(p: Vector3, r: float) -> void:
	_keep.append(Rect2(p.x - r, p.z - r, r * 2.0, r * 2.0))

func count() -> int:
	return _planted

# ---- asset access ---------------------------------------------------------------------------------------------------
static func _asset_meshes(id: String) -> Array:
	if _meshes.has(id):
		return _meshes[id]
	var out: Array = []
	var path := "%s%s/%s_1k.gltf" % [ROOT, id, id]
	if ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		if ps != null:
			var inst := ps.instantiate()
			_collect(inst, out)
			inst.free()
	elif OS.has_feature("editor") and FileAccess.file_exists(path):
		# dev fallback before the first editor import: parse the glTF at runtime (never used in exported builds)
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(path), st) == OK:
			var root := doc.generate_scene(st)
			if root != null:
				_collect(root, out)
				root.free()
	_meshes[id] = out
	return out

static func _collect(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append((n as MeshInstance3D).mesh)
	for ch in n.get_children():
		_collect(ch, out)

## One-time material swap on the shared glTF meshes: the scan's outline with two flat palette greens, bark in one flat brown.
static func _tune(mesh: Mesh, tint: Color) -> void:
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s)
		if m is BaseMaterial3D:
			var bm := m as BaseMaterial3D
			if bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or bm.albedo_texture == null:
				var bark := StandardMaterial3D.new()
				bark.albedo_color = Color("4e463d")
				bark.roughness = 0.9
				bark.cull_mode = BaseMaterial3D.CULL_DISABLED
				mesh.surface_set_material(s, bark)
				continue
			var flat := ShaderMaterial.new()
			flat.shader = FLAT
			flat.set_shader_parameter("cutout", bm.albedo_texture)
			flat.set_shader_parameter("lit", Color("708354") * tint.lightened(0.3))
			flat.set_shader_parameter("shade", Color("475c40") * tint.lightened(0.3))
			mesh.surface_set_material(s, flat)

## True when every asset of at least one kind loaded (tests: skip visual checks when false).
static func available() -> bool:
	return not _asset_meshes("grass_medium_02").is_empty()

# ---- placement ------------------------------------------------------------------------------------------------------
func _pick(mix: Dictionary) -> StringName:
	var total := 0.0
	for k in mix:
		total += float(mix[k])
	var r := rng.randf() * total
	for k in mix:
		r -= float(mix[k])
		if r <= 0.0:
			return k
	return mix.keys()[0]

func _in_keep(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	for r in _keep:
		if (r as Rect2).has_point(q):
			return true
	return false

## Floor test for p (feet at p.y): not inside any collision box 0.12 m up, and some box under it within 0.1 m.
func _grounded(p: Vector3) -> bool:
	return not c._solid_at(p + Vector3(0, 0.12, 0)) and c._solid_at(p - Vector3(0, 0.1, 0))

func _put(kind: StringName, p: Vector3, scale_mul := 1.0, basis_override = null, check := true) -> bool:
	if not enabled:
		return false
	if check and (_in_keep(p) or not _grounded(p)):
		return false
	# Not out of a machine or a crate that stands there: the leaves reach a hand further than the root.
	if check and c._cols_near(AABB(p + Vector3(-0.45, 0.1, -0.45), Vector3(0.9, 0.4, 0.9))).any(func(i: int) -> bool:
			return c._prop_cols.has(i) and c._col_aabb(i).intersects(AABB(p + Vector3(-0.45, 0.1, -0.45), Vector3(0.9, 0.4, 0.9)))):
		return false
	var def: Dictionary = KINDS[kind]
	var ms: Array = _asset_meshes(def["id"])
	if ms.is_empty():
		return false
	var idx: Array = def["m"]
	var vi := rng.randi() % idx.size()
	if int(idx[vi]) >= ms.size():
		return false
	var sr: Vector2 = def["s"]
	var s := rng.randf_range(sr.x, sr.y) * scale_mul
	var b: Basis
	if basis_override != null:
		b = (basis_override as Basis) * Basis.from_scale(Vector3(s, s, s))
	else:
		b = Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, s * rng.randf_range(0.85, 1.2), s))
	var key := "%s|%d|%d|%d|%d" % [kind, vi, floori(p.x / CELL), floori(p.y / 6.0), floori(p.z / CELL)]
	if not _batches.has(key):
		_batches[key] = []
	(_batches[key] as Array).append(Transform3D(b, p))
	_planted += 1
	return true

func _n(n: float) -> int:
	return maxi(0, roundi(n * density))

## Random fill of a rect at height y.
func patch(r: Rect2, y: float, n: float, mix: Dictionary) -> void:
	for i in _n(n):
		_put(_pick(mix), Vector3(rng.randf_range(r.position.x, r.end.x), y, rng.randf_range(r.position.y, r.end.y)))

## Tufts along a seam / wall base / curb a -> b, jittered `spread` m sideways (cracks in the ground).
func line(a: Vector3, b: Vector3, n: float, spread: float, mix: Dictionary) -> void:
	for i in _n(n):
		var t := rng.randf()
		var p := a.lerp(b, t)
		var d := (b - a)
		var side := Vector3(-d.z, 0, d.x).normalized()
		p += side * rng.randf_range(-spread, spread)
		_put(_pick(mix), p, 1.0 - 0.3 * absf(t - 0.5))

## Cluster around a base (pole, planter, rubble pile, cover box).
func ring(center: Vector3, radius: float, n: float, mix: Dictionary) -> void:
	for i in _n(n):
		var a := rng.randf() * TAU
		var d := radius * (0.55 + 0.45 * sqrt(rng.randf()))
		_put(_pick(mix), center + Vector3(cos(a) * d, 0, sin(a) * d))

## Leafy fans climbing a wall: `base` on the wall surface at ground level, `normal` pointing out of the wall.
func creeper(base: Vector3, normal: Vector3, w: float, h: float) -> void:
	if not enabled:
		return
	var n := normal.normalized()
	var tang := Vector3.UP.cross(n).normalized()
	var rows := maxi(1, ceili(h / 1.1))
	for row in rows:
		var fill := 1.0 - float(row) / float(rows) * 0.6
		var cols := maxi(1, roundi(w / 0.9 * fill * density))
		for k in cols:
			var u := (float(k) + rng.randf()) / float(cols) - 0.5
			var p := base + tang * (u * w) + Vector3(0, 0.25 + row * 1.0 + rng.randf() * 0.4, 0) + n * 0.08
			# fern fan lies on the wall: local +Y = wall normal, random roll around it
			var y_axis := n
			var x_axis := tang.rotated(n, rng.randf() * TAU)
			var z_axis := x_axis.cross(y_axis).normalized()
			_put(&"leaf", p, 1.0 - 0.25 * row / float(rows), Basis(x_axis, y_axis, z_axis), false)

## Planter box (collision + cover-free) with bushes and flowers on top. size = x, y, z.
func planter(base: Vector3, size: Vector3, mat: StringName = &"concrete") -> void:
	if not enabled or _in_keep(base) or not _grounded(base):
		return
	c.box(base, size, mat)
	var top := base + Vector3(0, size.y, 0)
	var area := Rect2(base.x - size.x * 0.4, base.z - size.z * 0.4, size.x * 0.8, size.z * 0.8)
	for i in maxi(2, _n(size.x * size.z * 2.2)):
		_put(_pick(SHRUBBY), Vector3(rng.randf_range(area.position.x, area.end.x), top.y, rng.randf_range(area.position.y, area.end.y)), 1.0, null, false)

## Small tree: thin trunk (collision) + three canopy clumps. base = foot, h = trunk + crown height.
func tree(base: Vector3, h: float) -> void:
	if not enabled or _in_keep(base) or not _grounded(base):
		return
	if _asset_meshes("shrub_02").is_empty():
		return
	var lean := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.02, 0.07))
	var th := h * 0.62
	c.vcyl(base, 0.2, th, &"wood", 8, lean, 0.11)
	c.colbox(base, Vector3(0.4, th, 0.4))
	var top: Vector3 = base + lean * Vector3(0, th, 0)
	for i in 3:
		var a := rng.randf() * TAU
		var q := top + Vector3(cos(a) * 0.5, h * 0.12 * i - 0.5, sin(a) * 0.5)
		_put(&"canopy", q, h / 4.2, null, false)
	# root flare / weeds at the foot
	ring(base, 0.7, 5, LUSH)

# ---- build ----------------------------------------------------------------------------------------------------------
## Creates one MultiMeshInstance3D per (kind, variant, 14 m cell) so visibility ranges cull whole cells.
func finish() -> void:
	if _batches.is_empty():
		return
	var root := Node3D.new()
	root.name = "Vegetation"
	for key in _batches:
		var parts: PackedStringArray = String(key).split("|")
		var kind := StringName(parts[0])
		var def: Dictionary = KINDS[kind]
		var ms: Array = _asset_meshes(def["id"])
		var mesh: Mesh = ms[int((def["m"] as Array)[int(parts[1])])]
		_tune(mesh, def["tint"])
		var xfs: Array = _batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if ChunkBase.tracing:
			mi.set_meta(&"boxes", xfs)      # headless checks cannot read instance transforms back
		mi.name = "%s_%s" % [parts[0], parts[1]]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if def["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = def["range"]
		mi.visibility_range_end_margin = 4.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		root.add_child(mi)
	c.add_child(root)
	_batches.clear()

static func paths() -> Array:
	var out := {}
	for k in KINDS:
		var path := "%s%s/%s_1k.gltf" % [ROOT, KINDS[k]["id"], KINDS[k]["id"]]
		if ResourceLoader.exists(path):
			out[path] = true
	return out.keys()

## Loads every vegetation asset up front (call from a warm-up step so the first outdoor chunk does not parse glTF mid-game).
static func warm() -> void:
	for k in KINDS:
		var d: Dictionary = KINDS[k]
		for m in _asset_meshes(d["id"]):
			_tune(m, d["tint"])
