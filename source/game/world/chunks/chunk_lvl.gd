class_name ChunkLvl
extends ChunkBase
## Base for the LVL vertical-route chunks (atrium, garage, courtyard, split forks/merges, skybridge/underpass lanes).
## Adds modelled props, lash hazard scenes, railings and floors with holes on top of ChunkBase without changing its behaviour.

static var _scene_cache := {}
static var _cache_lock := Mutex.new()

## Pin models and materials on the main thread before worker builds or dynamic attachment.
static func hazard_paths() -> Array:
	return (HAZARD_SCENES.values() + [FuseCabinet.MODEL, HvFence.MODEL, WallFan.MODEL, HydraulicPress.MODEL, DropEdge.MODEL] + TrapHazard.models()).filter(func(p: String) -> bool: return ResourceLoader.exists(p))

static func warm_hazards() -> void:
	HazardMats.keys()
	for path in hazard_paths():
		_scene(path)

static func _scene(path: String) -> PackedScene:
	_cache_lock.lock()
	var ps: PackedScene = _scene_cache.get(path)
	if ps == null and ResourceLoader.exists(path):
		ps = load(path) as PackedScene
		_scene_cache[path] = ps
	_cache_lock.unlock()
	return ps

## Modelled prop (glb, assets/models/env/...): visual only, built with the static layer (worker thread), its own collision stripped.
## Gameplay collision stays a colbox()/cover_col() the caller adds. Validated like every dressed kit (moved out of walls or dropped).
func prop(path: String, pos: Vector3, yaw := 0.0, scale_ := 1.0) -> void:
	if path.ends_with("/concrete_barrier.glb"):
		_road_barrier(pos, Basis(Vector3.UP, yaw), scale_)
		return
	var ps := _scene(path)
	if ps == null:
		return
	var pn := ps.instantiate() as Node3D
	PropMats.style_environment(pn)
	_strip_bodies(pn)
	pn.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_), pos)
	add_child(pn)
	_register_kit(pn, StringName(path.get_file().get_basename()))

## Modelled in place of the scan (same 1.57 x 1.11 x 0.44 m): stepped profile, chamfers, two lifting eyes, one worn band.
func _road_barrier(pos: Vector3, turn: Basis, s: float) -> void:
	for part: Array in [[0.12, Vector3(1.57, 0.24, 0.44), 0.04], [0.42, Vector3(1.55, 0.36, 0.34), 0.05], [0.83, Vector3(1.53, 0.46, 0.25), 0.045]]:
		ChunkDress.bevel_box(self, pos + turn * Vector3(0, part[0], 0) * s, part[1] * s, &"concrete", part[2], turn)
	ChunkDress.bevel_box(self, pos + turn * Vector3(0, 0.86, 0) * s, Vector3(1.0, 0.15, 0.262) * s, &"paint_yellow", 0.01, turn)
	for x: float in [-0.48, 0.48]:
		vboxc(pos + turn * Vector3(x, 0.05, 0) * s, Vector3(0.24, 0.1, 0.446) * s, &"trim", turn)
		for dx: float in [-0.04, 0.04]:
			vpipe(pos + turn * Vector3(x + dx, 1.05, 0) * s, pos + turn * Vector3(x + dx, 1.105, 0) * s, 0.012, &"steel", 6)
		vpipe(pos + turn * Vector3(x - 0.045, 1.103, 0) * s, pos + turn * Vector3(x + 0.045, 1.103, 0) * s, 0.012, &"steel", 6)

## Only the rails stop shots. The gaps are smaller than a player capsule, the posts are drawn only.
func railing(a: Vector3, b: Vector3, collide := true) -> void:
	var d := b - a
	if d.cross(Vector3.UP).is_zero_approx():
		return
	var top := Vector3(0, 1.05, 0)
	vbar(a + top, b + top, 0.06, &"steel", 0.05)
	vbar(a + top * 0.5, b + top * 0.5, 0.04, &"steel", 0.04)
	vbar(a + Vector3(0, 0.08, 0), b + Vector3(0, 0.08, 0), 0.02, &"steel", 0.12)
	var n := maxi(1, int(ceil(a.distance_to(b) / 1.5)))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		vbar(p, p + top, 0.05, &"steel", 0.05)
	if collide:
		var mid := (a + b) * 0.5
		var frame := Basis.looking_at(d, Vector3.UP)
		_col_xf(Transform3D(frame, mid + top), Vector3(0.06, 0.05, d.length()), false)
		_col_xf(Transform3D(frame, mid + top * 0.5), Vector3(0.04, 0.04, d.length()), false)
		_col_xf(Transform3D(frame, mid + Vector3.UP * 0.08), Vector3(0.02, 0.12, d.length()), false)

## Floor with a rectangular hole (stair well / drop hole): slab x0..x1, z0..z1 at height y minus the hole hx0..hx1, hz0..hz1.
func floor_hole(x0: float, x1: float, z0: float, z1: float, y: float, hx0: float, hx1: float, hz0: float, hz1: float, mat: StringName, thick := 0.4) -> void:
	if hz1 < z1:
		floor_(x0, x1, hz1, z1, y, mat, thick)
	if hz0 > z0:
		floor_(x0, x1, z0, hz0, y, mat, thick)
	if hx0 > x0:
		floor_(x0, hx0, hz0, hz1, y, mat, thick)
	if hx1 < x1:
		floor_(hx1, x1, hz0, hz1, y, mat, thick)

## Model props come with collision bodies: drop them (chunk collision is authoritative), keep their meshes.
static func _strip_bodies(n: Node) -> void:
	for c in n.get_children():
		if c is CollisionObject3D:
			for m in c.get_children():
				if m is MeshInstance3D:
					var mx: Transform3D = c.transform * m.transform
					c.remove_child(m)
					n.add_child(m)
					m.transform = mx
			n.remove_child(c)
			c.free()
		else:
			_strip_bodies(c)

## Cover from a real kit prop (PropLibrary id, design system): invisible cover collision + the prop scaled to the envelope.
func prop_cover(base: Vector3, id: StringName, size: Vector3, yaw := 0.0, sideways := false) -> void:
	if bare and id != &"tank_horizontal":
		return
	cover_col(base, size)
	ChunkDress.kit(self, id, base, size, sideways, yaw)

# ---- no ghost floors ---------------------------------------------------------------------------------------------------------
## Every flat visual top a player (or a grapple landing) could stand on gets collision: ceiling trusses, roof glass, light housings,
## deck plates drawn with v* helpers. Recorded while the layout runs, checked after it (collision is complete then): a top with no
## collision within 0.35 m below gets a thin collision-only slab (no navmesh). Only boxes >= 0.29 m in both footprint axes count.
var _vis_tops: Array = []      ## [Transform3D, Vector3 size]

func _add_mesh(xf: Transform3D, size: Vector3, mat: StringName) -> void:
	super._add_mesh(xf, size, mat)
	if built or absf(xf.basis.y.normalized().y) < 0.99:
		return
	var s := xf.basis.get_scale() * size
	if s.x >= 0.29 and s.z >= 0.29 and s.y <= 1.5:
		_vis_tops.append([xf, size])

func _resolve_kits() -> void:
	super._resolve_kits()
	_support_tops()

## Layouts are fixed per scene. Reuse the support geometry computed while registering the library.
static var _supports := {}

func _support_tops() -> void:
	var key := scene_file_path
	_cache_lock.lock()
	var cached = _supports.get(key)
	_cache_lock.unlock()
	if cached != null:
		for pair in cached:
			_add_support(pair[0], pair[1])
		_vis_tops.clear()
		return
	var supports := []
	for t in _vis_tops:
		var xf: Transform3D = t[0]
		var size: Vector3 = t[1]
		var up := xf.basis.y.normalized() * signf(xf.basis.y.y)
		var top_c := xf.origin + up * size.y * 0.5 * xf.basis.get_scale().y
		var ax := xf.basis.x * 0.5 * size.x
		var az := xf.basis.z * 0.5 * size.z
		var bad := false
		for o in [Vector3.ZERO, ax * 0.7 + az * 0.7, ax * 0.7 - az * 0.7, -ax * 0.7 + az * 0.7, -ax * 0.7 - az * 0.7]:
			if not _held_at(top_c + o):
				bad = true
				break
		if bad:
			var th := minf(0.12, size.y)
			var c := top_c - up * th * 0.5
			var cxf := Transform3D(xf.basis.orthonormalized(), c)
			var csize := Vector3(size.x, th, size.z) * xf.basis.get_scale()
			supports.append([cxf, csize])
			_add_support(cxf, csize)
	if not key.is_empty():
		_cache_lock.lock()
		_supports[key] = supports
		_cache_lock.unlock()
	_vis_tops.clear()

func _add_support(cxf: Transform3D, csize: Vector3) -> void:
	_cols.append([cxf.affine_inverse(), csize * 0.5])
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = csize
	cs.shape = sh
	cs.transform = cxf
	cs.name = "TopCol"
	_solid.add_child(cs)

## Collision right under (<= 0.35 m) or around the top point p (the floor scan's tolerance).
func _held_at(p: Vector3) -> bool:
	if _solid_at(p + Vector3(0, 0.05, 0)):
		return true
	var y := 0.0
	while y <= 0.35:
		if _solid_at(p - Vector3(0, y, 0)):
			return true
		y += 0.05
	return false
