class_name ChunkBase
extends Node3D
## Base of every graybox chunk scene. Subclasses implement `_layout()` using the helpers below (boxes merge into one mesh per
## material, collision lives in two bodies: "Solid" and "WallrunSolid" (group wallrun)). `build_static()` is thread-safe
## (nodes are only created, never added to the tree); `build_dynamic()` adds the small interactive set (glass, shutters,
## fixtures, barrels) on the main thread and `clear_dynamic()` removes it so pooled chunks come back clean.

@export var chunk_id: StringName = &""
@export var variant := ""

const DOOR_W := 3.0
const DOOR_H := 3.5

var built := false
var def_data := {}                    ## filled by _layout via helpers
var _ent: Array = []
var _ext: Array = []
var _slots: Array = []
var _covers := PackedVector3Array()
var _anchors := PackedVector3Array()
var _hazards: Array = []
var _alts := PackedStringArray()
var _wallrun_n := 0
var _meshes := {}                     ## key -> {v, n, i} and optional uv
var _solid: StaticBody3D
var _wall: StaticBody3D
var _dyn_specs: Array = []            ## [{kind, ...}] instantiated by build_dynamic
var _dyn: Node3D
var _dyn_i := 0                       ## next spec to build (budgeted build)
var _dyn_state := 0                   ## 0 idle, 1 building, 2 finished
var bounds := AABB()
var _sky := {}                        ## {ground_y, x_in} visual skyline backdrop (outdoor chunks)
var _nav_v := PackedVector3Array()    ## collision triangles (chunk space) for the shared navmesh bake
var _cols: Array = []                 ## [inverse xf, half size] of every collision box (marker validation, chunk space)
var stair_runs: Array = []            ## [{a, b, width}] chunk-space stair flights (QA: tests/smoke_stairs walks every one)
var _kits: Array = []                 ## [{model, id}] dressed prop models, validated against walls after _layout (GP-WLD)
var _prop_cols := {}                  ## _cols index -> true for cover boxes (props, not structure)
var _backfill: Array = []             ## AABBs of collision-only slabs under bottom-level floors (no tunnelling through thin ground)
var skipped_kits := PackedStringArray()   ## kit props removed because they could not be moved out of a wall

# ---- subclass API -------------------------------------------------------------------------------------------------
func _layout() -> void:
	pass

func set_bounds(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	bounds = AABB(Vector3(x0, y0, z0), Vector3(x1 - x0, y1 - y0, z1 - z0))

func entry(pos: Vector3, type: StringName = ConnectorDef.DOOR) -> void:
	_ent.append(ConnectorDef.make(type, true, pos, Vector3(0, 0, 1)))

func exit_(pos: Vector3, facing := Vector3(0, 0, -1), type: StringName = ConnectorDef.DOOR) -> void:
	_ext.append(ConnectorDef.make(type, false, pos, facing))

func slot(pos: Vector3, role: StringName = &"ground") -> void:
	_slots.append({"pos": pos, "role": role})

func alt(name_: String) -> void:
	if not _alts.has(name_):
		_alts.append(name_)

const HAZARD_SCENES := {
	&"electric": "res://game/world/hazards/fuse_cabinet.tscn",
	&"electric_closed": "res://game/world/hazards/fuse_cabinet_closed.tscn",
	&"live_wire": "res://game/world/hazards/hv_fence.tscn",
	&"fan": "res://game/world/hazards/wall_fan.tscn",
	&"press": "res://game/world/hazards/hydraulic_press.tscn",
	&"void": "res://game/world/hazards/drop_edge.tscn",
	&"spikes": "res://game/world/hazards/spike_wall.tscn",
	&"roller": "res://game/world/hazards/scrap_roller.tscn",
	&"press_feed": "res://game/world/hazards/press_feed.tscn",
	&"transformer": "res://game/world/hazards/transformer.tscn",
	&"gas_tank": "res://game/world/hazards/gas_tank.tscn",
	&"rebar": "res://game/world/hazards/rebar.tscn",
	&"saw_bench": "res://game/world/hazards/saw_bench.tscn",
	&"furnace_mouth": "res://game/world/hazards/furnace_mouth.tscn",
	&"live_puddle": "res://game/world/hazards/live_puddle.tscn",
	&"meat_hooks": "res://game/world/hazards/meat_hooks.tscn",
	&"forklift": "res://game/world/hazards/forklift.tscn",
	&"chipper": "res://game/world/hazards/chipper.tscn",
	&"shop_window": "res://game/world/hazards/shop_window.tscn",
	&"car_alarm": "res://game/world/hazards/car_alarm.tscn",
}

## Older layouts give the floor point. Spike scenes use the centre of the contact box.
func hazard(pos: Vector3, kind: StringName) -> void:
	hazard_scene(kind, pos + Vector3.UP * 0.95 if kind == &"spikes" else pos)

## One slot and one budgeted scene per hazard, with the local +Z entry direction retained for spawns.
func hazard_scene(kind: StringName, pos: Vector3, yaw := 0.0) -> void:
	if not HAZARD_SCENES.has(kind):
		push_error("Unknown hazard " + kind)
		return
	for existing in _hazards:
		if existing.kind == kind and pos.distance_squared_to(existing.pos) < 0.04:
			return
	_hazards.append({"pos": pos, "kind": kind, "yaw": yaw})
	_dyn_specs.append({"kind": &"hazard_scene", "type": kind, "pos": pos, "yaw": yaw})

func anchor(pos: Vector3) -> void:
	_anchors.append(pos)

## Box with its bottom-center at `base` (y = floor of the box), merged into the chunk mesh.
func box(base: Vector3, size: Vector3, mat: StringName, wallrun := false, collide := true) -> void:
	boxc(base + Vector3(0, size.y * 0.5, 0), size, mat, wallrun, collide)

## Box centered at `c`.
func boxc(c: Vector3, size: Vector3, mat: StringName, wallrun := false, collide := true) -> void:
	boxx(Transform3D(Basis.IDENTITY, c), size, mat, wallrun, collide)

func boxx(xf: Transform3D, size: Vector3, mat: StringName, wallrun := false, collide := true) -> void:
	_add_mesh(xf, size, mat)
	if collide:
		_col_xf(xf, size, wallrun)

func _col_xf(xf: Transform3D, size: Vector3, wallrun: bool) -> void:
	_nav_box(xf, size)
	_cols.append([xf.affine_inverse(), size * 0.5])
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = xf
	if wallrun:
		_wall.add_child(cs)
		_wallrun_n += 1
	else:
		_solid.add_child(cs)

## Collision + nav only (same data as box()), the caller draws the visual with v* helpers.
func colbox(base: Vector3, size: Vector3, wallrun := false) -> void:
	_col_xf(Transform3D(Basis.IDENTITY, base + Vector3(0, size.y * 0.5, 0)), size, wallrun)

## Cover block whose look is drawn by the caller (same collision and cover markers as cover()).
func cover_col(base: Vector3, size: Vector3) -> void:
	_prop_cols[_cols.size()] = true
	colbox(base, size)
	_covers.append(base + Vector3(0, 0, size.z * 0.5 + 0.8))
	_covers.append(base + Vector3(0, 0, -size.z * 0.5 - 0.8))

## Cover block (crate, car...) + a `cover_point` marker beside it.
func cover(base: Vector3, size: Vector3, mat: StringName) -> void:
	_prop_cols[_cols.size()] = true
	box(base, size, mat)
	_covers.append(base + Vector3(0, 0, size.z * 0.5 + 0.8))
	_covers.append(base + Vector3(0, 0, -size.z * 0.5 - 0.8))

## Ramp/stairs-like slope from a to b (bottom edge a, top edge b), width along the perpendicular, thickness down.
func ramp(a: Vector3, b: Vector3, width: float, mat: StringName, thick := 0.4) -> void:
	var d := b - a
	var len_ := d.length()
	var fwd := d / len_
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd).normalized()
	boxx(Transform3D(Basis(side, up, -fwd), (a + b) * 0.5 - up * thick * 0.5), Vector3(width, thick, len_), mat)

## Stairs from a (bottom front) to b (top): one smooth collision slab (the player has no step-up) + non-colliding treads.
## Steel mats render as an open fire-escape stair (thin treads, risers, stringers, rails); others as solid concrete steps.
func stairs(a: Vector3, b: Vector3, width: float, mat: StringName) -> void:
	stair_runs.append({"a": a, "b": b, "width": width})
	var run := Vector3(b.x - a.x, 0, b.z - a.z)
	var rise := b.y - a.y
	var steps := maxi(2, int(absf(rise) / 0.22))
	var dir := run.normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var sx := run.length() / steps
	var sy := rise / steps
	var d := b - a
	var fwd := d.normalized()
	var up := side.cross(fwd).normalized()
	_col_only(Transform3D(Basis(side, up, -fwd), (a + b) * 0.5 - up * 0.3), Vector3(width, 0.6, d.length()))
	var basis := Basis(side, Vector3.UP, -dir)
	if mat == &"steel" or mat == &"steel_light":
		_open_stairs(a, b, width, mat, steps, dir, side, sx, sy, basis)
		return
	var y0 := minf(a.y, b.y) - 0.3
	# The treads are drawn as solid blocks down to the floor. Fill them, or you could walk into the stair from behind.
	var blocks := maxi(2, ceili(run.length() / 0.9))
	for i in blocks:
		var from := a.lerp(b, float(i) / blocks)
		var to := a.lerp(b, float(i + 1) / blocks)
		var tall := minf(from.y, to.y) - 0.32 - y0
		if tall > 0.4:
			_col_only(Transform3D(basis, Vector3((from.x + to.x) * 0.5, y0 + tall * 0.5, (from.z + to.z) * 0.5)), Vector3(width - 0.02, tall, run.length() / blocks))
	for i in steps:
		var center := a + dir * (sx * (i + 0.5))
		var top := a.y + sy * (i + 0.5)
		boxx(Transform3D(basis, Vector3(center.x, (y0 + top) * 0.5, center.z)), Vector3(width, top - y0, sx), mat, false, false)

func _open_stairs(a: Vector3, b: Vector3, width: float, mat: StringName, steps: int, dir: Vector3, side: Vector3, sx: float, sy: float, basis: Basis) -> void:
	for i in steps:
		var front := a + dir * (sx * i)
		var top := a.y + sy * (i + 0.5)
		var mid := a + dir * (sx * (i + 0.5))
		_add_mesh(Transform3D(basis, Vector3(mid.x, top - 0.03, mid.z)), Vector3(width, 0.06, sx + 0.05), mat)
		# Slightly narrower than the tread, otherwise both side faces share one plane.
		_add_mesh(Transform3D(basis, Vector3(front.x, top - sy * 0.5 - 0.03, front.z)), Vector3(width - 0.014, absf(sy), 0.035), &"steel")
	var low := a + Vector3(0, sy * 0.5, 0)
	var high := b + Vector3(0, -sy * 0.5, 0)
	for sgn in [-1.0, 1.0]:
		var off: Vector3 = side * (sgn * (width * 0.5 - 0.027))
		vbar(low + off - Vector3(0, 0.17, 0), high + off - Vector3(0, 0.17, 0), 0.07, &"steel", 0.3)
		vbar(low + off + Vector3(0, 0.95, 0), high + off + Vector3(0, 0.95, 0), 0.05, &"steel", 0.05)
		vbar(low + off + Vector3(0, 0.5, 0), high + off + Vector3(0, 0.5, 0), 0.03, &"steel", 0.03)
		var posts := maxi(2, int(ceil(a.distance_to(b) / 1.6)))
		for k in posts + 1:
			var t := float(k) / posts
			var pp: Vector3 = low.lerp(high, t) + off
			vbar(pp - Vector3(0, 0.12, 0), pp + Vector3(0, 0.95, 0), 0.045, &"steel", 0.045)
func _col_only(xf: Transform3D, size: Vector3) -> void:
	_nav_box(xf, size)
	_cols.append([xf.affine_inverse(), size * 0.5])
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = xf
	_solid.add_child(cs)

## Window in a wall of plane x (z-span z0..z1): glass of width w centered at zc between sill and top (heights above y0).
func window_x(x: float, z0: float, z1: float, y0: float, y1: float, zc: float, w: float, sill: float, top: float, mat: StringName, thick := 0.5) -> void:
	box(Vector3(x, y0, (z0 + zc - w * 0.5) * 0.5), Vector3(thick, y1 - y0, zc - w * 0.5 - z0), mat, true)
	box(Vector3(x, y0, (z1 + zc + w * 0.5) * 0.5), Vector3(thick, y1 - y0, z1 - zc - w * 0.5), mat, true)
	box(Vector3(x, y0, zc), Vector3(thick, sill, w), mat)
	box(Vector3(x, y0 + top, zc), Vector3(thick, y1 - y0 - top, w), mat)
	glass(Vector3(x, y0 + (sill + top) * 0.5, zc), Vector3(0.12, top - sill, w))

func pillar(base: Vector3, h: float, s := 0.7, mat: StringName = &"steel") -> void:
	box(base, Vector3(s, h, s), mat)

## Floor slab whose top is at y.
func floor_(x0: float, x1: float, z0: float, z1: float, y: float, mat: StringName, thick := 0.5, wallrun := false) -> void:
	boxc(Vector3((x0 + x1) * 0.5, y - thick * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, thick, z1 - z0), mat, wallrun)
	# bottom-level ground (nothing below it in this chunk): hidden collision backfill so fast falls / seams can't tunnel through
	if not wallrun and thick < BACKING and bounds.has_volume() and (y - thick) - bounds.position.y < 0.8:
		_add_backfill(x0, x1, z0, z1, y - thick, BACKING - thick)

const BACKING := 1.2   ## minimum collision depth under walkable bottom-level ground

func _add_backfill(x0: float, x1: float, z0: float, z1: float, y_bottom: float, h: float) -> void:
	var size := Vector3(x1 - x0, h, z1 - z0)
	var c := Vector3((x0 + x1) * 0.5, y_bottom - h * 0.5, (z0 + z1) * 0.5)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = c
	cs.name = "Backfill"
	_solid.add_child(cs)
	_backfill.append(AABB(c - size * 0.5, size))

## Wall in the plane z, from x0 to x1, with 3 x 3.5 door openings at the given x centers (lintel closes the rest).
func wall_z(z: float, x0: float, x1: float, y0: float, y1: float, doors: Array, mat: StringName, thick := 0.5, wallrun := true, open_w := DOOR_W, open_h := DOOR_H) -> void:
	var cur := x0
	var ds := doors.duplicate()
	ds.sort()
	for dx in ds:
		var l: float = dx - open_w * 0.5
		var r: float = dx + open_w * 0.5
		if l > cur:
			box(Vector3((cur + l) * 0.5, y0, z), Vector3(l - cur, y1 - y0, thick), mat, wallrun)
		boxc(Vector3(dx, y0 + open_h + (y1 - y0 - open_h) * 0.5, z), Vector3(open_w, y1 - y0 - open_h, thick), mat, false)
		_frame_z(dx, z, y0, open_w, open_h, thick)
		cur = r
	if cur < x1:
		box(Vector3((cur + x1) * 0.5, y0, z), Vector3(x1 - cur, y1 - y0, thick), mat, wallrun)

## Wall in the plane x, from z0 to z1 (z0 < z1), with door openings at the given z centers.
func wall_x(x: float, z0: float, z1: float, y0: float, y1: float, doors: Array, mat: StringName, thick := 0.5, wallrun := true, open_w := DOOR_W, open_h := DOOR_H) -> void:
	var cur := z0
	var ds := doors.duplicate()
	ds.sort()
	for dz in ds:
		var l: float = dz - open_w * 0.5
		var r: float = dz + open_w * 0.5
		if l > cur:
			box(Vector3(x, y0, (cur + l) * 0.5), Vector3(thick, y1 - y0, l - cur), mat, wallrun)
		boxc(Vector3(x, y0 + open_h + (y1 - y0 - open_h) * 0.5, dz), Vector3(thick, y1 - y0 - open_h, open_w), mat, false)
		cur = r
	if cur < z1:
		box(Vector3(x, y0, (cur + z1) * 0.5), Vector3(thick, y1 - y0, z1 - cur), mat, wallrun)

func _frame_z(dx: float, z: float, y0: float, w: float, h: float, thick: float) -> void:
	box(Vector3(dx - w * 0.5 - 0.09, y0, z), Vector3(0.22, h - 0.006, thick + 0.1), &"steel", false, false)
	box(Vector3(dx + w * 0.5 + 0.09, y0, z), Vector3(0.22, h - 0.006, thick + 0.1), &"steel", false, false)

## Dynamic requests (created on the main thread by build_dynamic)
func glass(c: Vector3, size: Vector3) -> void:
	# The pane's steel frame starts at its outline. Pull it 6 mm out of the reveal so the two never share a plane.
	size = Vector3(size.x - 0.012 if size.x > 0.3 else size.x, size.y - 0.012 if size.y > 0.3 else size.y, size.z - 0.012 if size.z > 0.3 else size.z)
	_dyn_specs.append({"kind": &"glass", "pos": c, "size": size})

func shutter(c: Vector3, size: Vector3) -> void:
	_dyn_specs.append({"kind": &"shutter", "pos": c, "size": size})

func fixture(pos: Vector3, kind: int, length: float) -> void:
	_dyn_specs.append({"kind": &"fixture", "pos": pos, "type": kind, "length": length})

func barrel(pos: Vector3) -> void:
	_hazards.append({"pos": pos, "kind": &"barrel"})
	_dyn_specs.append({"kind": &"barrel", "pos": pos})

## Unshadowed warm omni (interiors have no sun).
func light(pos: Vector3, range_: float, energy: float, color := Color(1.0, 0.88, 0.7)) -> void:
	_dyn_specs.append({"kind": &"light", "pos": pos, "range": range_, "energy": energy, "color": color})

func reverb(c: Vector3, size: Vector3, preset: StringName) -> void:
	_dyn_specs.append({"kind": &"reverb", "pos": c, "size": size, "preset": preset})

# ---- build --------------------------------------------------------------------------------------------------------
func build_static() -> void:
	if built:
		return
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = 1
	_solid.add_to_group(&"surface_concrete")
	_wall = StaticBody3D.new()
	_wall.name = "WallrunSolid"
	_wall.collision_layer = 1
	_wall.add_to_group(&"wallrun")
	_wall.add_to_group(&"surface_concrete")
	add_child(_solid)
	add_child(_wall)
	_layout()
	_resolve_kits()
	_seam_plates()
	_fix_markers()
	_flush_mesh()
	_build_skyline()
	_markers()
	set_meta(&"fx_biome", fx_biome())
	built = true

## Collision-only plate under every connector, 0.6 m into the neighbour: two chunks' floors meet exactly on the connector plane,
## and a zero-overlap seam lets rays, small props and ragdolls slip through. Top = connector height, so nothing sticks out.
func _seam_plates() -> void:
	for c in _ent + _ext:
		var cd := c as ConnectorDef
		var f := Vector3(cd.facing.x, 0, cd.facing.z).normalized()
		var across := Vector3(absf(f.z), 0, absf(f.x))
		var size := across * (DOOR_W + 0.8) + Vector3(absf(f.x), 0, absf(f.z)) * 1.2 + Vector3(0, 0.4, 0)
		var xf := Transform3D(Basis.IDENTITY, cd.pos + Vector3(0, -0.2, 0))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.transform = xf
		cs.name = "SeamPlate"
		_solid.add_child(cs)

## True if chunk-space point p lies inside any collision box.
func _solid_at(p: Vector3) -> bool:
	for c in _cols:
		var l: Vector3 = (c[0] as Transform3D) * p
		var h: Vector3 = c[1]
		if absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z:
			return true
	return false

## Floor top under p within +0.6 / -0.8 m (NAN if none).
func _floor_y(p: Vector3) -> float:
	var y := p.y + 0.6
	if _solid_at(Vector3(p.x, y, p.z)):
		return NAN
	while y > p.y - 0.8:
		y -= 0.05
		if _solid_at(Vector3(p.x, y, p.z)):
			return y + 0.05
	return NAN

const _RING := [Vector3.ZERO, Vector3(0.38, 0, 0), Vector3(-0.38, 0, 0), Vector3(0, 0, 0.38), Vector3(0, 0, -0.38),
	Vector3(0.27, 0, 0.27), Vector3(-0.27, 0, 0.27), Vector3(0.27, 0, -0.27), Vector3(-0.27, 0, -0.27)]

## A standing 0.6 x 1.7 m body fits at p (feet) with floor under it.
func _marker_ok(p: Vector3) -> bool:
	if is_nan(_floor_y(p)):
		return false
	for hgt in [0.2, 0.9, 1.75]:
		for o in _RING:
			if _solid_at(p + o + Vector3(0, hgt, 0)):
				return false
	return true

## Moves spawn slots / cover points that sit inside geometry, past a ledge or over a hole to the nearest valid spot
## (rings up to 2.5 m, floor snapped); drops cover points with no valid spot. Enemies path to these, so a bad one means an
## enemy walking into a wall or off a roof.
func _fix_markers() -> void:
	for s in _slots:
		var p = _valid_near(s["pos"])
		if p != null:
			s["pos"] = p
	var keep := PackedVector3Array()
	for c in _covers:
		var p = _valid_near(c, 1.2)
		if p != null:
			keep.append(p)
	_covers = keep

func _valid_near(p0: Vector3, max_r := 6.0) -> Variant:
	var fy := _floor_y(p0)
	if not is_nan(fy) and _marker_ok(Vector3(p0.x, fy, p0.z)):
		return Vector3(p0.x, fy, p0.z)
	for r in [0.4, 0.8, 1.2, 1.6, 2.0, 2.5, 3.0, 3.5, 4.0, 5.0, 6.0]:
		if r > max_r:
			break
		var n := int(ceil(TAU * r / 0.4))
		for k in n:
			var a := TAU * k / n
			var p := p0 + Vector3(cos(a) * r, 0, sin(a) * r)
			if not bounds.has_volume() or (p.x > bounds.position.x + 0.4 and p.x < bounds.end.x - 0.4 and p.z > bounds.position.z + 0.4 and p.z < bounds.end.z - 0.4):
				var y := _floor_y(p)
				if not is_nan(y) and _marker_ok(Vector3(p.x, y, p.z)):
					return Vector3(p.x, y, p.z)
	return null

const OPAQUE_SHELL := [
	&"concrete", &"concrete_dark", &"concrete_wet", &"brick", &"brick_dark", &"steel",
	&"steel_light", &"trim", &"trim_light", &"panel_blue", &"panel_green", &"corrugated",
	&"corrugated_rust", &"rust", &"asphalt", &"paint_white", &"paint_yellow",
	&"panel_sand", &"wood", &"paint_red", &"paint_blue", &"paint_green", &"hazard", &"earth", &"rock"]

# Per build only. A common plane can hold several structural materials, plus
# painted stripes. Keep touching edges in the same layer, lift only actual
# overlaps. No draw-call, physics, nav or collision changes.
var _layers: Dictionary = {}

static func _face_lift(layers: Dictionary, side: int, face: AABB) -> float:
	var axis := side >> 1
	var u := (axis + 1) % 3
	var v := (axis + 2) % 3
	var key := Vector2i(side, roundi(face.position[axis] * 1000.0))
	var patch := Rect2(face.position[u], face.position[v], face.size[u], face.size[v])
	var bucket: Array = layers.get(key, [])
	var layer := 0
	var inside := patch.grow(-0.0001)
	for index in range(0, bucket.size(), 2):
		if inside.intersects(bucket[index]):
			layer = maxi(layer, int(bucket[index + 1]) + 1)
	bucket.append(patch)
	bucket.append(layer)
	layers[key] = bucket
	return minf(0.0066, layer * 0.0011)

## The same for the upright faces of boxes turned around Y (splayed walls, angled gates).
static func _turned_lift(layers: Dictionary, n: Vector3, center: Vector3, half_len: float, half_h: float) -> float:
	var key := Vector4i(roundi(n.x * 400.0), roundi(n.z * 400.0), roundi(n.dot(center) * 500.0), 7)
	var along := center.x * n.z - center.z * n.x
	var patch := Rect2(along - half_len, center.y - half_h, half_len * 2.0, half_h * 2.0)
	var bucket: Array = layers.get(key, [])
	var layer := 0
	var inside := patch.grow(-0.0001)
	for index in range(0, bucket.size(), 2):
		if inside.intersects(bucket[index]):
			layer = maxi(layer, int(bucket[index + 1]) + 1)
	bucket.append(patch)
	bucket.append(layer)
	layers[key] = bucket
	return minf(0.0066, layer * 0.0011)


## Blended or cut-out surfaces keep their authored draw order. Everything else joins the shared plane layers.
const NO_LIFT := [&"contact", &"grime", &"grime_heavy", &"stain", &"stain_heavy", &"wet_film", &"soil_soft", &"moss_soft", &"pane_warm", &"pane_cool"]

func _add_mesh(xf: Transform3D, size: Vector3, mat: StringName) -> void:
	# A bar along X or Z arrives with permuted axes. As a plain box it takes part in the plane layers too.
	if xf.basis != Basis.IDENTITY and mat not in NO_LIFT:
		var b := xf.basis
		if absf(b.x.x) + absf(b.x.y) + absf(b.x.z) < 1.00002 and absf(b.y.x) + absf(b.y.y) + absf(b.y.z) < 1.00002 \
				and absf(b.x.length_squared() - 1.0) < 0.00002 and absf(b.y.length_squared() - 1.0) < 0.00002 and absf(b.z.length_squared() - 1.0) < 0.00002:
			size = (b.x.abs() * size.x + b.y.abs() * size.y + b.z.abs() * size.z)
			xf = Transform3D(Basis.IDENTITY, xf.origin)
	var e: Dictionary = _meshes.get(mat, {})
	if e.is_empty():
		e = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
		_meshes[mat] = e
		# Glazed box faces and ChunkDress._mask_quad share one material
		# batch. Supply UVs even when a box is the first pane in the room.
		if mat == &"pane_warm" or mat == &"pane_cool":
			e["uv"] = PackedVector2Array()
	# Only compare opaque axis-aligned box faces in this room and material.
	# Alpha layers, glass and the skyline retain their authored draw order.
	if xf.basis == Basis.IDENTITY and not e.has("planes") and mat in OPAQUE_SHELL:
		e["planes"] = [{}, {}, {}, {}, {}, {}]
	if not e.has("layers") and mat not in NO_LIFT:
		e["layers"] = _layers
	ChunkBase.append_box(e, xf, size)

## Appends the 6 faces of a box (centered at xf origin) to a {v, n, i} surface dictionary.
static func append_box(e: Dictionary, xf: Transform3D, size: Vector3, skip_bottom := false) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, -h.y, h.z)],
		[Vector3.LEFT, Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z), Vector3(-h.x, -h.y, -h.z)],
		[Vector3.UP, Vector3(-h.x, h.y, -h.z), Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z)],
		[Vector3.DOWN, Vector3(-h.x, -h.y, h.z), Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z)],
		[Vector3.BACK, Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)],
		[Vector3.FORWARD, Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)],
	]
	var v: PackedVector3Array = e["v"]
	var nn: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var compare := xf.basis == Basis.IDENTITY and e.has("layers")
	var planes: Array = e.get("planes", [])
	var turned := not compare and e.has("layers") and xf.basis.y == Vector3.UP and size.y > 0.4
	for fi in faces.size():
		if skip_bottom and fi == 3:
			continue
		var f: Array = faces[fi]
		var lift := Vector3.ZERO
		if compare:
			# Separate normal buckets preserve both sides of touching solids. Equal
			# centre and full span alone imply equal corners for an axis-aligned face.
			var axis: Vector3 = f[0]
			var span := size * (Vector3.ONE - axis.abs())
			var key := AABB(xf.origin + axis * h - span * 0.5, span)
			if not planes.is_empty():
				var seen: Dictionary = planes[fi]
				if seen.has(key):
					continue
				seen[key] = true
			lift = axis * _face_lift(e.layers, fi, key)
		var base := v.size()
		var n: Vector3 = (xf.basis * (f[0] as Vector3)).normalized()
		if turned and (fi == 2 or fi == 3):
			# Bounding rectangle of the turned face: a few faces move without need, by a millimetre.
			var reach := xf.basis.x.abs() * h.x + xf.basis.z.abs() * h.z
			lift = n * _face_lift(e.layers, fi, AABB(xf.origin + n * h.y - reach, reach * 2.0))
		elif turned:
			lift = n * _turned_lift(e.layers, n, xf.origin + n * (h.x if fi < 2 else h.z), h.z if fi < 2 else h.x, h.y)
		for k in 4:
			v.append(xf * (f[k + 1] as Vector3) + lift)
			nn.append(n)
		if e.has("uv"):
			# The +/-X faces start with a vertical edge, the others with
			# a horizontal one. Append only after the face survives culling.
			if fi < 2:
				e["uv"].append_array(PackedVector2Array([Vector2.DOWN, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE]))
			else:
				e["uv"].append_array(PackedVector2Array([Vector2.DOWN, Vector2.ONE, Vector2.RIGHT, Vector2.ZERO]))
		ii.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
	e["v"] = v
	e["n"] = nn
	e["i"] = ii

## Frustum / cylinder along local Y (centered at xf origin), smooth side normals, optional caps.
static func append_cyl(e: Dictionary, xf: Transform3D, r_bot: float, r_top: float, height: float, seg: int, caps := true) -> void:
	var v: PackedVector3Array = e["v"]
	var nn: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var hh := height * 0.5
	var base := v.size()
	var slope := (r_bot - r_top) / maxf(height, 0.0001)
	for k in seg + 1:
		var a := TAU * float(k) / seg
		var dir := Vector3(cos(a), 0, sin(a))
		var n := (xf.basis * (dir + Vector3(0, slope, 0))).normalized()
		v.append(xf * (dir * r_bot + Vector3(0, -hh, 0)))
		nn.append(n)
		v.append(xf * (dir * r_top + Vector3(0, hh, 0)))
		nn.append(n)
	for k in seg:
		var i0 := base + k * 2
		ii.append_array(PackedInt32Array([i0, i0 + 2, i0 + 1, i0 + 1, i0 + 2, i0 + 3]))
	if caps:
		for top in [false, true]:
			var c := v.size()
			var y := hh if top else -hh
			var r := r_top if top else r_bot
			var n := (xf.basis * Vector3(0, 1 if top else -1, 0)).normalized()
			v.append(xf * Vector3(0, y, 0))
			nn.append(n)
			for k in seg + 1:
				var a := TAU * float(k) / seg
				v.append(xf * Vector3(cos(a) * r, y, sin(a) * r))
				nn.append(n)
			for k in seg:
				if top:
					ii.append_array(PackedInt32Array([c, c + 1 + k, c + 2 + k]))
				else:
					ii.append_array(PackedInt32Array([c, c + 2 + k, c + 1 + k]))
	e["v"] = v
	e["n"] = nn
	e["i"] = ii

func _surf(mat: StringName) -> Dictionary:
	var e: Dictionary = _meshes.get(mat, {})
	if e.is_empty():
		e = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
		_meshes[mat] = e
	return e

# ---- visual-only helpers (no collision, no nav, no markers) ---------------------------------------------------------
## Box, bottom-center at `base`, rotated `yaw` around Y.
func vbox(base: Vector3, size: Vector3, mat: StringName, yaw := 0.0) -> void:
	_add_mesh(Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, size.y * 0.5, 0)), size, mat)

func vboxc(c: Vector3, size: Vector3, mat: StringName, basis := Basis.IDENTITY) -> void:
	_add_mesh(Transform3D(basis, c), size, mat)

## Cylinder / frustum standing on `base` (axis +Y), rotated by `basis`.
func vcyl(base: Vector3, r: float, h: float, mat: StringName, seg := 12, basis := Basis.IDENTITY, r_top := -1.0) -> void:
	var xf := Transform3D(basis, base + basis * Vector3(0, h * 0.5, 0))
	if basis == Basis.IDENTITY and mat not in NO_LIFT:
		# Collars, tanks and hoods often start on the same level: keep their end caps on separate planes too.
		var rt := r if r_top < 0.0 else r_top
		var low := ChunkBase._face_lift(_layers, 3, AABB(base - Vector3(r, 0, r) * 0.7, Vector3(r, 0, r) * 1.4))
		var high := ChunkBase._face_lift(_layers, 2, AABB(base + Vector3(-rt * 0.7, h, -rt * 0.7), Vector3(rt, 0, rt) * 1.4))
		xf.origin.y += (high - low) * 0.5
		h += high + low
	append_cyl(_surf(mat), xf, r, r if r_top < 0.0 else r_top, h, seg)

## Square bar from a to b.
func vbar(a: Vector3, b: Vector3, thick: float, mat: StringName, thick2 := -1.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var fwd := d / l
	var ref := Vector3.UP if absf(fwd.y) < 0.95 else Vector3.RIGHT
	var side := fwd.cross(ref).normalized()
	var up := side.cross(fwd).normalized()
	_add_mesh(Transform3D(Basis(side, up, -fwd), (a + b) * 0.5), Vector3(thick, thick if thick2 < 0.0 else thick2, l), mat)

## Round pipe from a to b.
func vpipe(a: Vector3, b: Vector3, r: float, mat: StringName, seg := 8) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var ref := Vector3.RIGHT if absf(y.x) < 0.95 else Vector3.FORWARD
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	append_cyl(_surf(mat), Transform3D(Basis(x, y, z), (a + b) * 0.5), r, r, l, seg)

func _flush_mesh() -> void:
	var am := ArrayMesh.new()
	var keys := _meshes.keys()
	for k in keys:
		var e: Dictionary = _meshes[k]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = e["v"]
		arr[Mesh.ARRAY_NORMAL] = e["n"]
		arr[Mesh.ARRAY_INDEX] = e["i"]
		if e.has("uv"):
			arr[Mesh.ARRAY_TEX_UV] = e["uv"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(k))
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = am
	add_child(mi)
	_meshes.clear()
	_layers.clear()

func _markers() -> void:
	var root := Node3D.new()
	root.name = "Markers"
	add_child(root)
	var i := 0
	for s in _slots:
		var m := Marker3D.new()
		m.name = "Slot%d" % i
		m.position = s["pos"]
		m.set_meta(&"role", s["role"])
		m.add_to_group(&"spawn_slot")
		root.add_child(m)
		i += 1
	i = 0
	for c in _covers:
		var m := Marker3D.new()
		m.name = "Cover%d" % i
		m.position = c
		m.add_to_group(&"cover_point")
		root.add_child(m)
		i += 1
	i = 0
	for a in _anchors:
		var m := Marker3D.new()
		m.name = "Anchor%d" % i
		m.position = a
		m.add_to_group(&"grapple_anchor")
		root.add_child(m)
		i += 1
	i = 0
	for h in _hazards:
		var m := Marker3D.new()
		m.name = "Hazard%d" % i
		m.position = h["pos"]
		m.set_meta(&"kind", h["kind"])
		m.add_to_group(&"hazard_slot")
		root.add_child(m)
		i += 1

## Synchronous build of every interactive node (regenerate / tests). The streamer uses build_dynamic_begin + build_dynamic_step instead.
func build_dynamic() -> void:
	build_dynamic_begin()
	while not build_dynamic_step(1 << 40):
		pass

## Starts a budgeted build: clears the old set and opens an empty holder; build_dynamic_step() then creates the specs a few at a time.
func build_dynamic_begin() -> void:
	clear_dynamic()
	_dyn = Node3D.new()
	_dyn.name = "Dynamic"
	add_child(_dyn)
	_dyn_i = 0
	_dyn_state = 1

## Creates specs until `budget_us` microseconds are spent (at least one per call). Returns true once everything exists.
func build_dynamic_step(budget_us: int) -> bool:
	if _dyn == null or not is_instance_valid(_dyn):
		_dyn_state = 0
		return true
	var t0 := Time.get_ticks_usec()
	while _dyn_i < _dyn_specs.size():
		_build_spec(_dyn_specs[_dyn_i])
		_dyn_i += 1
		if _dyn_i < _dyn_specs.size() and Time.get_ticks_usec() - t0 >= budget_us:
			return false
	if _dyn_state == 1:
		_dyn_state = 2
		_build_extra_dynamic()
		if Time.get_ticks_usec() - t0 >= budget_us:
			return true
	return true

## Hook for chunk scripts that add their own interactive/lit nodes to _dyn (after all specs).
func _build_extra_dynamic() -> void:
	pass

func _build_spec(s: Dictionary) -> void:
	match s["kind"]:
		&"glass":
			var g := BreakableGlass.new()
			g.size = s["size"]
			g.position = s["pos"]
			_dyn.add_child(g)
		&"shutter":
			var d := RollerDoor.new()
			d.name = "Shutter"
			d.size = s["size"]
			d.position = s["pos"]
			_dyn.add_child(d)
		&"fixture":
			var f := SwingingFixture.new()
			f.kind = s["type"]
			f.length = s["length"]
			f.position = s["pos"]
			_dyn.add_child(f)
		&"barrel":
			var b := ExplosiveBarrel.new()
			b.position = s["pos"] + Vector3(0, 0.5, 0)
			_dyn.add_child(b)
		&"hazard_scene":
			var path: String = HAZARD_SCENES[s["type"]]
			var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
			if scene != null:
				var trap := scene.instantiate() as Node3D
				trap.transform = Transform3D(Basis(Vector3.UP, s["yaw"]), s["pos"])
				_dyn.add_child(trap)
		&"light":
			var l := OmniLight3D.new()
			l.position = s["pos"]
			l.omni_range = s["range"]
			l.light_energy = s["energy"]
			l.light_color = s["color"]
			l.shadow_enabled = false
			_dyn.add_child(l)
		&"reverb":
			var r := ReverbZone.new()
			r.preset = s["preset"]
			r.size = s["size"]
			r.position = s["pos"]
			_dyn.add_child(r)

func clear_dynamic() -> void:
	if _dyn != null and is_instance_valid(_dyn):
		if _dyn.get_parent() == self:
			remove_child(_dyn)
		_dyn.free()          # immediately: a removed-but-not-yet-freed prop would still get signals while out of the tree
	_dyn = null

func make_def(def_id: StringName, biome: StringName, weight: float, tags: PackedStringArray) -> ChunkDef:
	var d := ChunkDef.new()
	d.id = def_id
	d.scene_path = scene_file_path
	d.biome = biome
	d.weight = weight
	d.tags = tags
	d.bounds = bounds
	d.entries = _ent.duplicate()
	d.exits = _ext.duplicate()
	d.spawn_slots = _slots.duplicate()
	d.cover_points = _covers.duplicate()
	d.anchors = _anchors.duplicate()
	d.hazard_slots = _hazards.duplicate()
	d.wallrun_surfaces = _wallrun_n
	d.alt_routes = _alts
	d.nav_verts = _nav_v
	return d

## Colour-grade profile name (game/fx/data/profile_<name>.tres, falls back to hall): hall, factory, street, roof, tunnel.
func fx_biome() -> StringName:
	return &"hall"

## Subclasses return {biome, weight, tags}.
func meta() -> Dictionary:
	return {"biome": &"warehouse", "weight": 1.0, "tags": PackedStringArray(["combat_room"])}

func _nav_box(xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var c: Array = []
	for i in 8:
		c.append(xf * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for t in [[0, 2, 1], [1, 2, 3], [4, 5, 6], [5, 7, 6], [0, 1, 4], [1, 5, 4], [2, 6, 3], [3, 6, 7], [0, 4, 2], [2, 4, 6], [1, 3, 5], [3, 7, 5]]:
		for k in [0, 2, 1]:   # Godot front faces are clockwise
			_nav_v.append(c[t[k]])

# ---- skyline backdrop ----------------------------------------------------------------------------------------------
## Request distant low-poly city blocks on both sides (x beyond +-x_in) plus a hazy city floor at ground_y. Separate mesh, no shadows,
## hidden beyond 420 m. Visual only.
## style: &"city" blocks on both sides, &"hills" wooded ridges all around, &"split" city on -x and ridges on +x.
func skyline(ground_y: float, x_in := 30.0, style: StringName = &"city") -> void:
	_sky = {"ground_y": ground_y, "x_in": x_in, "style": style}

func _build_skyline() -> void:
	if _sky.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(chunk_id) + variant) + 11
	var gy: float = _sky["ground_y"]
	var xin: float = _sky["x_in"]
	var zc := bounds.position.z + bounds.size.z * 0.5
	var zh := bounds.size.z * 0.5 + 60.0
	_sky_groups.clear()
	var style: StringName = _sky.get("style", &"city")
	for side in [-1.0, 1.0]:
		if style == &"hills" or (style == &"split" and side > 0.0):
			_ridge_groups(rng, side)
			continue
		for row in 3:
			var x_edge := xin + row * 36.0 + rng.randf() * 10.0
			var z := zc - zh + rng.randf() * 12.0
			while z < zc + zh:
				var w := rng.randf_range(13.0, 32.0)
				var dep := rng.randf_range(18.0, 34.0)
				var top := rng.randf_range(34.0, 62.0) + row * 16.0
				var grp: Array = [[Vector3(side * (x_edge + dep * 0.5), gy + top * 0.5, z + w * 0.5), Vector3(dep, top, w)]]
				if rng.randf() < 0.55:
					var th := rng.randf_range(3.0, 9.0)
					grp.append([Vector3(side * (x_edge + dep * 0.5 + rng.randf_range(-3.0, 3.0)), gy + top + th * 0.5, z + w * 0.5), Vector3(dep * 0.55, th, w * 0.5)])
				_sky_groups.append(grp)
				z += w + rng.randf_range(4.0, 14.0)
	if style != &"hills":
		# The street axis needs a skyline as well: looking along the route ended in bare haze.
		for end: float in [-1.0, 1.0]:
			for k in range(-4, 5):
				var top := rng.randf_range(9.0, 34.0)
				var w := rng.randf_range(17.0, 25.0)
				var z := zc + end * (bounds.size.z * 0.5 + 62.0 + rng.randf() * 44.0)
				var block: Array = [[Vector3(k * 23.0, (top + gy) * 0.5, z), Vector3(w, top - gy, 20.0)]]
				if k % 2:
					block.append([Vector3(k * 23.0 + 2.0, top + 2.0, z), Vector3(9.0, 4.0, 12.0)])
				_sky_groups.append(block)
	for v: Vector3 in _vistas:
		# The street runs on past the fence between two rows of houses. A neighbouring room hides it like any other block.
		var face := bounds.end.z if v.z > 0.0 else bounds.position.z
		_sky_groups.append([[Vector3(v.x, -0.56, face + v.z * 31.0), Vector3(v.y + 9.0, 1.0, 60.0), &"road"]])
		for s in [-1.0, 1.0]:
			for i in 4:
				var tall := rng.randf_range(9.0, 19.0)
				_sky_groups.append([[Vector3(v.x + s * (v.y * 0.5 + 12.5), (tall + gy) * 0.5, face + v.z * (9.5 + i * 14.0)), Vector3(15.0, tall - gy, 13.2)]])
	if _sky.get("grove", false):
		_grove_groups(rng)
	if style == &"hills":
		# Close the view along the route as well. Each ridge is its own group, so a neighbouring room still hides it.
		for end: float in [-1.0, 1.0]:
			for k in range(-3, 4):
				var size := Vector3(rng.randf_range(40.0, 56.0), rng.randf_range(15.0, 27.0) - gy, rng.randf_range(30.0, 42.0))
				var z := zc + end * (bounds.size.z * 0.5 + (62.0 if _sky.get("grove", false) else 34.0) + rng.randf() * 12.0)
				_sky_groups.append([[Vector3(k * 30.0, gy + size.y * 0.5, z + end * size.z * 0.5), size, &"hill"]])
	_sky_hidden.clear()
	_sky_floor = _backdrop_floor([])
	_emit_skyline()

## Woodland that simply carries on past the edge of the room: tiles of ground with trees, each its own group, so a
## neighbouring room replaces exactly the tiles it stands on.
func _grove_groups(rng: RandomNumberGenerator) -> void:
	var b := bounds
	var xs := [b.position.x - 62.0, b.position.x - 40.0, b.position.x - 18.0, b.position.x, b.end.x, b.end.x + 18.0, b.end.x + 40.0, b.end.x + 62.0]
	var zs := [b.position.z - 62.0, b.position.z - 40.0, b.position.z - 18.0, b.position.z, b.end.z, b.end.z + 18.0, b.end.z + 40.0, b.end.z + 62.0]
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			if i == 3 and j == 3:
				continue
			var lo := Vector2(xs[i], zs[j])
			var hi := Vector2(xs[i + 1], zs[j + 1])
			var mid := (lo + hi) * 0.5
			var group: Array = [[Vector3(mid.x, -0.56, mid.y), Vector3(hi.x - lo.x, 1.0, hi.y - lo.y), &"meadow"]]
			for k in int((hi.x - lo.x) * (hi.y - lo.y) / 42.0):
				var h := rng.randf_range(7.5, 14.5)
				var at := Vector2(rng.randf_range(lo.x + 1.6, hi.x - 1.6), rng.randf_range(lo.y + 1.6, hi.y - 1.6))
				group.append([Vector3(at.x, h * 0.5 - 0.1, at.y), Vector3(h * 0.31, h, h * 0.31), &"tree"])
			_sky_groups.append(group)

## Three stacked, slightly turned skirts and a trunk: the far relative of forest_mesh.pine().
static func _append_far_tree(e: Dictionary, tower: AABB) -> void:
	var c := tower.get_center()
	var h := tower.size.y
	var r := tower.size.x * 0.5
	for i in 3:
		var y := tower.position.y + h * (0.32 + i * 0.235)
		var turn := Basis(Vector3.UP, c.x * 1.3 + c.z + i * 0.7)
		append_cyl(e, Transform3D(turn, Vector3(c.x, y + h * 0.04, c.z)), r * (1.0 - i * 0.26), 0.02, h * 0.38, 6, false)
	append_cyl(e, Transform3D(Basis.IDENTITY, Vector3(c.x, tower.position.y + h * 0.11, c.z)), h * 0.016, h * 0.014, h * 0.22, 5, false)

## Two overlapping rows of ridges along one side.
func _ridge_groups(rng: RandomNumberGenerator, side: float) -> void:
	var gy: float = _sky["ground_y"]
	var zc := bounds.position.z + bounds.size.z * 0.5
	var zh := bounds.size.z * 0.5 + 60.0
	for row in 2:
		var z := zc - zh
		while z < zc + zh:
			var size := Vector3(rng.randf_range(30.0, 42.0), rng.randf_range(11.0, 20.0) + row * 15.0 - gy, rng.randf_range(38.0, 58.0))
			var x := side * (float(_sky["x_in"]) + (50.0 if _sky.get("grove", false) else 0.0) + row * 34.0 + rng.randf() * 7.0 + size.x * 0.5)
			_sky_groups.append([[Vector3(x, gy + size.y * 0.5, z + size.z * 0.5), size, &"hill"]])
			z += size.z * 0.62

## Faceted mound inside the box `tower`, irregular but fixed per position. Flat normals carry the shading.
static func _append_ridge(e: Dictionary, tower: AABB, ground_y: float) -> void:
	var c := tower.get_center()
	var rings := [[tower.position.y, 1.0], [ground_y + (tower.end.y - ground_y) * 0.42, 0.84], [ground_y + (tower.end.y - ground_y) * 0.8, 0.5], [tower.end.y, 0.015]]
	var seg := 9
	var v: PackedVector3Array = e["v"]
	var nn: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var pts: Array[PackedVector3Array] = []
	for r in rings.size():
		var line := PackedVector3Array()
		for k in seg:
			var a := TAU * (k + 0.5 * (r % 2)) / seg
			var wob := 1.0 if r == 0 else 0.78 + 0.22 * absf(sin(c.x * 1.7 + c.z * 0.9 + k * 2.3 + r * 1.1))
			var y: float = rings[r][0] - (0.0 if r == 0 or r == rings.size() - 1 else (tower.end.y - ground_y) * 0.10 * absf(sin(c.z + k * 1.9 + r)))
			line.append(Vector3(c.x + cos(a) * tower.size.x * 0.5 * rings[r][1] * wob, y, c.z + sin(a) * tower.size.z * 0.5 * rings[r][1] * wob))
		pts.append(line)
	for r in rings.size() - 1:
		for k in seg:
			var j := (k + 1) % seg
			for tri: Array in [[pts[r][k], pts[r][j], pts[r + 1][k]], [pts[r][j], pts[r + 1][j], pts[r + 1][k]]]:
				var n: Vector3 = ((tri[2] as Vector3) - (tri[0] as Vector3)).cross((tri[1] as Vector3) - (tri[0] as Vector3)).normalized()
				var out: Vector3 = ((tri[0] as Vector3) + tri[1] + tri[2]) / 3.0 - c
				if n.dot(Vector3(out.x, 0.0, out.z)) < 0.0:
					n = -n
					tri = [tri[0], tri[2], tri[1]]
				var base := v.size()
				for p: Vector3 in tri:
					v.append(p)
					nn.append(n)
				ii.append_array(PackedInt32Array([base, base + 1, base + 2]))
	e["v"] = v
	e["n"] = nn
	e["i"] = ii

var _vistas: Array[Vector3] = []      ## (x centre, width, +1 near end / -1 far end): gaps in the end wall with a street beyond
var _sky_groups: Array = []           ## [[ [center, size], ... ]] one entry per skyline building (+ rooftop box), chunk space
var _sky_hidden := {}                 ## group index -> true: building removed because another chunk occupies its space
var _sky_mi: MeshInstance3D
var _sky_floor := 0.0

## The distant ground spans 780 m, crossing other rooms even when their buildings
## are hidden. Keep it below all occupied bounds, including the owner's basement.
func _backdrop_floor(others: Array) -> float:
	var level := minf(_sky["ground_y"], bounds.position.y - 20.0)
	for other: AABB in others:
		level = minf(level, other.position.y - 2.0)
	return level

## Extend only building bases, preserving roof heights and rooftop equipment.
## Use exactly the same footprint and elevation for avoidance and drawing.
func _tower_box(box: Array) -> AABB:
	var volume := AABB((box[0] as Vector3) - (box[1] as Vector3) * 0.5, box[1])
	if volume.position.y <= float(_sky["ground_y"]) + 0.01:
		volume.size.y += volume.position.y - _sky_floor
		volume.position.y = _sky_floor
	return volume

## Hides skyline buildings that intersect any of `others` (AABBs in this chunk's space: the bounds of the other placed chunks, so a
## turning route never runs through the distant-city backdrop of an earlier chunk). Recomputed on every attach (pooled chunks move). Returns how many buildings are hidden.
func skyline_avoid(others: Array) -> int:
	if _sky_groups.is_empty():
		return 0
	var previous := _sky_floor
	_sky_floor = _backdrop_floor(others)
	var hidden := {}
	for gi in _sky_groups.size():
		for box in _sky_groups[gi]:
			var bb := _tower_box(box).grow(2.0)
			var hit := false
			for o in others:
				if bb.intersects(o as AABB):
					hit = true
					break
			if hit:
				hidden[gi] = true
				break
	if previous != _sky_floor or hidden.size() != _sky_hidden.size() or hidden.keys() != _sky_hidden.keys():
		_sky_hidden = hidden
		_emit_skyline()
	return hidden.size()

func _emit_skyline() -> void:
	var gy: float = _sky["ground_y"]
	var zc := bounds.position.z + bounds.size.z * 0.5
	var e := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var bays := PackedVector2Array()
	var meadow := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var trees := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var roads := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var ridges := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	for gi in _sky_groups.size():
		if _sky_hidden.has(gi):
			continue
		for box in _sky_groups[gi]:
			var tower := _tower_box(box)
			if box.size() > 2 and box[2] == &"road":
				append_box(roads, Transform3D(Basis.IDENTITY, tower.get_center()), tower.size, true)
				continue
			if box.size() > 2 and box[2] == &"meadow":
				append_box(meadow, Transform3D(Basis.IDENTITY, tower.get_center()), tower.size, true)
				continue
			if box.size() > 2 and box[2] == &"tree":
				_append_far_tree(trees, tower)
				continue
			if box.size() > 2:
				_append_ridge(ridges, tower, gy)
				continue
			var size := tower.size
			append_box(e, Transform3D(Basis.IDENTITY, tower.get_center()), size, true)
			# Match append_box's two X faces, roof and two Z faces. Whole bays avoid sliced windows at corners.
			var floors := Vector2(0, maxf(1, roundf(size.y / 3.35)))
			var x := Vector2(maxf(1, roundf(size.x / 2.45)), 0)
			var z := Vector2(maxf(1, roundf(size.z / 2.45)), 0)
			bays.append_array(PackedVector2Array([
				floors, Vector2.ZERO, z, z + floors, floors, Vector2.ZERO, z, z + floors,
				Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
				floors, x + floors, x, Vector2.ZERO, floors, x + floors, x, Vector2.ZERO]))
	var am := ArrayMesh.new()
	if not (e["v"] as PackedVector3Array).is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = e["v"]
		arr[Mesh.ARRAY_NORMAL] = e["n"]
		arr[Mesh.ARRAY_INDEX] = e["i"]
		arr[Mesh.ARRAY_TEX_UV] = bays
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(&"skyline"))
	for pair in [[meadow, &"skyline_meadow"], [trees, &"skyline_tree"]]:
		if (pair[0]["v"] as PackedVector3Array).is_empty():
			continue
		var part := []
		part.resize(Mesh.ARRAY_MAX)
		part[Mesh.ARRAY_VERTEX] = pair[0]["v"]
		part[Mesh.ARRAY_NORMAL] = pair[0]["n"]
		part[Mesh.ARRAY_INDEX] = pair[0]["i"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
		am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(pair[1]))
	if not (ridges["v"] as PackedVector3Array).is_empty():
		var land := []
		land.resize(Mesh.ARRAY_MAX)
		land[Mesh.ARRAY_VERTEX] = ridges["v"]
		land[Mesh.ARRAY_NORMAL] = ridges["n"]
		land[Mesh.ARRAY_INDEX] = ridges["i"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, land)
		am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(&"skyline_hill"))
	var g := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	append_box(g, Transform3D(Basis.IDENTITY, Vector3(0, _sky_floor - 0.5, zc)), Vector3(780, 1, 780), true)
	var shift: int = g["v"].size()
	g["v"].append_array(roads["v"])
	g["n"].append_array(roads["n"])
	for i: int in roads["i"]:
		g["i"].append(i + shift)
	var arr2 := []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = g["v"]
	arr2[Mesh.ARRAY_NORMAL] = g["n"]
	arr2[Mesh.ARRAY_INDEX] = g["i"]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
	am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(&"skyline_ground"))
	# horizon haze ring (UV.y = 0 at the bottom, 1 at the top)
	var fog := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	append_cyl(fog, Transform3D(Basis.IDENTITY, Vector3(0, (_sky_floor + gy) * 0.5 + 60.0, zc)), 360.0, 360.0, 120.0 + gy - _sky_floor, 28, false)
	var uv := PackedVector2Array()
	for k in fog["v"].size():
		uv.append(Vector2(0, 0 if (k % 2) == 0 else 1))
	var arr3 := []
	arr3.resize(Mesh.ARRAY_MAX)
	arr3[Mesh.ARRAY_VERTEX] = fog["v"]
	arr3[Mesh.ARRAY_NORMAL] = fog["n"]
	arr3[Mesh.ARRAY_TEX_UV] = uv
	arr3[Mesh.ARRAY_INDEX] = fog["i"]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr3)
	am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(&"skyline_fog"))
	if _sky_mi == null:
		_sky_mi = MeshInstance3D.new()
		_sky_mi.name = "Skyline"
		_sky_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sky_mi)
	_sky_mi.custom_aabb = AABB(Vector3(-400, _sky_floor - 5, zc - 400), Vector3(800, 300 + gy - _sky_floor, 800))
	_sky_mi.mesh = am
func append_collar(pos: Vector3, basis: Basis, r: float) -> void:
	append_cyl(_surf(&"steel"), Transform3D(basis, pos), r, r, 0.07, 10)

# ---- GP-WLD geometry validation (props out of walls, stairs, ground backing) ---------------------------------------------
func _register_kit(model: Node3D, id: StringName) -> void:
	PropMats.style_environment(model)
	_kits.append({"model": model, "id": id})

## Chunk-space AABB of the visible meshes of a dressed model.
static func model_aabb(n: Node3D, xf := Transform3D.IDENTITY) -> AABB:
	var t := xf * n.transform
	var out := AABB()
	var have := false
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out = t * (n as MeshInstance3D).mesh.get_aabb()
		have = true
	for ch in n.get_children():
		if ch is Node3D:
			var b := model_aabb(ch as Node3D, t)
			if b.size != Vector3.ZERO:
				out = b if not have else out.merge(b)
				have = true
	return out

static func _vmax(v: Vector3) -> float:
	return maxf(v.x, maxf(v.y, v.z))

func _col_aabb(i: int) -> AABB:
	var xf := (_cols[i][0] as Transform3D).affine_inverse()
	var h: Vector3 = _cols[i][1]
	return xf * AABB(-h, h * 2.0)

## Smallest penetration depth (m) of `a` into collision box `i` (<= 0 = no overlap). Tilted boxes (stair slabs) use a corner test.
func _pen(a: AABB, i: int) -> float:
	var inv: Transform3D = _cols[i][0]
	var h: Vector3 = _cols[i][1]
	var b := inv.basis
	var axis_aligned := absf(b.x.y) < 0.01 and absf(b.z.y) < 0.01 and absf(b.y.x) < 0.01 and absf(b.y.z) < 0.01
	if axis_aligned:
		var cb := _col_aabb(i)
		var lo := Vector3(maxf(a.position.x, cb.position.x), maxf(a.position.y, cb.position.y), maxf(a.position.z, cb.position.z))
		var hi := Vector3(minf(a.end.x, cb.end.x), minf(a.end.y, cb.end.y), minf(a.end.z, cb.end.z))
		var d := hi - lo
		return minf(d.x, minf(d.y, d.z))
	var inner := a.grow(-0.12)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0 or inner.size.z <= 0.0:
		return 0.0
	for k in 9:
		var p := inner.get_center() if k == 8 else inner.get_endpoint(k)
		var l := inv * p
		if absf(l.x) < h.x - 0.05 and absf(l.y) < h.y - 0.05 and absf(l.z) < h.z - 0.05:
			return 0.2
	return 0.0

## Structure boxes (walls, floors, stairs) that `a` sticks into by > tol on every axis. `ignore` = envelope boxes of the prop itself.
func _blockers(a: AABB, ignore: Array, tol := 0.1) -> Array:
	var out: Array = []
	for i in _cols.size():
		if _prop_cols.has(i) or ignore.has(i):
			continue
		if _pen(a, i) > tol:
			out.append(i)
	return out

## Collision boxes that are the prop's own envelope (same size, same place): exempt from its wall check.
func _envelope_cols(a: AABB) -> Array:
	var out: Array = []
	for i in _cols.size():
		var cb := _col_aabb(i)
		if _vmax((cb.size - a.size).abs()) < 0.6 and _vmax((cb.get_center() - a.get_center()).abs()) < 0.5:
			out.append(i)
	return out

## Runs after _layout: moves dressed kit props (<= 0.8 m) out of walls or removes them (the invisible envelope box stays).
func _resolve_kits() -> void:
	for k in _kits:
		var m: Node3D = k["model"]
		var bb := model_aabb(m, Transform3D.IDENTITY)
		if bb.size == Vector3.ZERO:
			continue
		var env := _envelope_cols(bb)
		if _blockers(bb, env).is_empty():
			continue
		var fixed := false
		for r in [0.1, 0.2, 0.3, 0.45, 0.6, 0.8]:
			for dir in [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
				var moved := AABB(bb.position + dir, bb.size)
				if _blockers(moved, env).is_empty():
					m.position += dir
					fixed = true
					break
			if fixed:
				break
		if not fixed:
			skipped_kits.append(String(k["id"]))
			if m.get_parent() == self:
				remove_child(m)
			m.free()
	# Add soft contacts at the final position, after removing or moving blocked props.
	for k in _kits:
		if k.has("footprint") and is_instance_valid(k["model"]):
			var placed: Node3D = k["model"]
			ChunkDress.contact(self, placed.position, k["footprint"], placed.rotation.y)
	_kits.clear()

## Problems found in the built chunk (empty = ok): props inside walls / outside bounds, stair volumes inside walls, unreachable
## landings, thin bottom-level ground. Used by tests/test_gp_wld_geometry.gd.
func validate_geometry() -> Array:
	var out: Array = []
	var lim := bounds.grow(0.4)
	for ch in get_children():
		if ch is Node3D and ch.name != &"Mesh" and ch.name != &"Skyline" and ch.name != &"Markers" and ch.name != &"Solid" and ch.name != &"WallrunSolid":
			var bb := model_aabb(ch as Node3D)
			if bb.size == Vector3.ZERO:
				continue
			var env := _envelope_cols(bb)
			var bl := _blockers(bb, env)
			if not bl.is_empty():
				out.append("prop %s %s inside structure box %s" % [ch.name, bb, _col_aabb(bl[0])])
			if bounds.has_volume() and not lim.encloses(bb):
				out.append("prop %s %s outside chunk bounds %s" % [ch.name, bb, bounds])
	for i in _cols.size():
		if not _prop_cols.has(i):
			continue
		var cb := _col_aabb(i)
		var bl := _blockers(cb, [], 0.12)
		if not bl.is_empty():
			out.append("cover box %s inside structure box %s" % [cb, _col_aabb(bl[0])])
	if bounds.has_volume():
		var bl2 := bounds.grow(0.55)
		for i in _cols.size():
			var cb2 := _col_aabb(i)
			if not bl2.encloses(cb2):
				out.append("collision box %s sticks out of chunk bounds %s (would sit inside the neighbour chunk)" % [cb2, bounds])
	for si in stair_runs.size():
		var r: Dictionary = stair_runs[si]
		out.append_array(_check_stairs(si, r["a"], r["b"], r["width"]))
	out.append_array(_check_backing())
	return out

func _column_free(p: Vector3, y0: float, y1: float) -> bool:
	var y := y0
	while y <= y1:
		if _solid_at(Vector3(p.x, y, p.z)):
			return false
		y += 0.2
	return true

func _check_stairs(si: int, a: Vector3, b: Vector3, width: float) -> Array:
	var out: Array = []
	var run := Vector3(b.x - a.x, 0, b.z - a.z)
	var dir := run.normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var rl := run.length()
	var bad := 0
	var t := 0.0
	while t <= rl:
		var sy := lerpf(a.y, b.y, t / rl)
		var c := a + dir * t
		for lat in [-width * 0.5 + 0.05, 0.0, width * 0.5 - 0.05]:
			var p: Vector3 = c + side * lat
			if not _column_free(p, sy + 0.5, sy + 1.7):
				bad += 1
		t += 0.5
	if bad > 0:
		out.append("stair %d (%s -> %s): %d samples of the flight volume are inside solid geometry" % [si, a, b, bad])
	for end in [[a - dir * 0.6, a.y, "lower"], [b + dir * 0.6, b.y, "upper"]]:
		var p: Vector3 = end[0]
		var ok := false
		for lat in [-width * 0.3, 0.0, width * 0.3]:
			var q: Vector3 = p + side * lat
			var fy := _floor_y(Vector3(q.x, float(end[1]), q.z))
			if not is_nan(fy) and absf(fy - float(end[1])) <= 0.4 and _column_free(q, fy + 0.3, fy + 1.7):
				ok = true
		if not ok:
			out.append("stair %d: %s landing at %s has no reachable floor" % [si, end[2], p])
	return out

func _depth_below(p: Vector3) -> float:
	var y := p.y
	var d := 0.0
	while d < 3.0:
		var q := Vector3(p.x, y - 0.05, p.z)
		var hit := _solid_at(q)
		if not hit:
			for bf in _backfill:
				if (bf as AABB).has_point(q):
					hit = true
					break
		if not hit:
			break
		y -= 0.1
		d += 0.1
	return d

func _check_backing() -> Array:
	var out: Array = []
	if not bounds.has_volume():
		return out
	for i in _cols.size():
		if _prop_cols.has(i):
			continue
		var cb := _col_aabb(i)
		if cb.size.y > 1.0 or cb.size.x < 1.5 or cb.size.z < 1.5 or cb.end.y - bounds.position.y > 1.0:
			continue
		var inv: Transform3D = _cols[i][0]
		if absf(inv.basis.x.y) > 0.01 or absf(inv.basis.z.y) > 0.01:
			continue
		for fx in [0.2, 0.5, 0.8]:
			for fz in [0.2, 0.5, 0.8]:
				var p := Vector3(cb.position.x + cb.size.x * fx, cb.end.y, cb.position.z + cb.size.z * fz)
				if _depth_below(p) < BACKING - 0.15:
					out.append("thin ground %s: only %.1f m of collision below at %s" % [cb, _depth_below(p), p])
					return out
	return out

# ---- resource pinning (GP-WLD) ----------------------------------------------------------------------------------------------
static var _held: Array = []

## Keeps the scenes / textures / shaders of the interactive props referenced for the whole run. Without a holder the barrel model
## (and its textures) is evicted whenever the last barrel is freed, and the next chunk with a barrel re-reads it from disk (~7 ms hitch).
static func hold_resources() -> void:
	if not _held.is_empty():
		return
	var paths: Array = [ExplosiveBarrel.MODEL, "res://game/world/props/hazard_barrel.gdshader", "res://game/data/default_combat.tres"]
	paths.append(ExplosiveBarrel.TEX % "diff_9f32f2d1")
	for k in PropCatalog.KINDS:
		paths.append(PropCatalog.KINDS[k]["model"])
	for p in paths:
		if ResourceLoader.exists(p):
			_held.append(load(p))
	Hazard.tile_mesh()
